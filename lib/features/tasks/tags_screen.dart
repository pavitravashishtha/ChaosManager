import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import 'drift_tags.dart';
import 'tasks_providers.dart';
import 'text_dialog.dart';

class TagsScreen extends ConsumerWidget {
  const TagsScreen({super.key});

  Future<String?> _ask(BuildContext context, String title,
          [String text = '']) =>
      showDialog<String>(
        context: context,
        builder: (_) => TextDialog(title: title, text: text),
      );

  Future<void> _add(BuildContext context, WidgetRef ref, [Tag? parent]) async {
    final tags = ref.read(driftTagsProvider);
    final name = await _ask(
      context,
      parent == null ? 'New tag' : 'New sub-tag of ${parent.name}',
    );
    if (name == null || name.isEmpty) return;

    await tags.add(name, parentId: parent?.id);
  }

  Future<void> _rename(BuildContext context, WidgetRef ref, Tag tag) async {
    final tags = ref.read(driftTagsProvider);
    final name = await _ask(context, 'Rename tag', tag.name);
    if (name == null || name.isEmpty) return;

    await tags.rename(tag.id, name);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Tag tag) async {
    final tags = ref.read(driftTagsProvider);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${tag.name}?'),
        content: const Text('Its sub-tags will be deleted too.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true) return;

    await tags.delete(tag.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = ref.watch(allTagsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Tags')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _add(context, ref),
        tooltip: 'New tag',
        child: const Icon(Icons.add),
      ),
      body: tags.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load tags: $e')),
        data: (list) {
          if (list.isEmpty) return const Center(child: Text('No tags yet'));

          final rows = asTree(list);
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 88), // Clear of the button.
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final (:tag, :depth) = rows[i];
              return ListTile(
                contentPadding:
                    EdgeInsets.only(left: 16.0 + depth * 24, right: 8),
                title: Text(tag.name),
                onTap: () => _rename(context, ref, tag),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.add),
                      tooltip: 'Add sub-tag',
                      onPressed: () => _add(context, ref, tag),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Delete tag',
                      onPressed: () => _delete(context, ref, tag),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
