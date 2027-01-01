import 'package:drift/drift.dart';

import '../../data/database.dart';

/// Tags and sub-tags, saved in the database.
class DriftTags {
  DriftTags(this._db);

  final AppDatabase _db;

  SimpleSelectStatement<$TagsTable, Tag> _visible() => _db.select(_db.tags)
    ..where((t) => t.deleted.equals(false))
    ..orderBy([
      (t) => OrderingTerm(expression: t.name),
      (t) => OrderingTerm(expression: t.id),
    ]);

  Stream<List<Tag>> watchAll() => _visible().watch();

  /// Leave out parentId to add a top-level tag.
  Future<void> add(String name, {String? parentId}) => _db
      .into(_db.tags)
      .insert(TagsCompanion.insert(name: name, parentId: Value(parentId)));

  Future<void> rename(String id, String name) =>
      _change([id], TagsCompanion(name: Value(name)));

  /// Deletes a tag and every sub-tag under it.
  Future<void> delete(String id) => _db.transaction(() async {
        final all = await _visible().get();
        final ids = [id];
        // The list grows while we walk it, so sub-sub-tags are found too.
        for (var i = 0; i < ids.length; i++) {
          ids.addAll(all.where((t) => t.parentId == ids[i]).map((t) => t.id));
        }
        await _change(ids, const TagsCompanion(deleted: Value(true)));
      });

  /// The ids of the tags on one task.
  Stream<Set<String>> watchTagsOf(String taskId) => _db
      .watchTaskTagsForTask(taskId)
      .map((links) => {for (final link in links) link.tagId});

  /// Puts a tag on a task (on: true) or takes it off (on: false).
  Future<void> setTag(String taskId, String tagId, bool on) =>
      // The transaction stops two quick taps from adding the same link twice.
      _db.transaction(
        () => on
            ? _db.addTaskTag(taskId, tagId)
            : _db.removeTaskTag(taskId, tagId),
      );

  Future<void> _change(List<String> ids, TagsCompanion changes) async {
    final query = _db.update(_db.tags)..where((t) => t.id.isIn(ids));
    await query.write(
      changes.copyWith(updatedAt: Value(DateTime.now().toUtc())),
    );
  }
}

/// Puts each tag's sub-tags right after it. depth is 0 for top-level tags.
List<({Tag tag, int depth})> asTree(List<Tag> tags) {
  final result = <({Tag tag, int depth})>[];

  void addChildren(String? parentId, int depth) {
    for (final tag in tags.where((t) => t.parentId == parentId)) {
      result.add((tag: tag, depth: depth));
      addChildren(tag.id, depth + 1);
    }
  }

  addChildren(null, 0);
  return result;
}
