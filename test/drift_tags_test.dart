import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/data/database.dart';
import 'package:planner/features/tasks/drift_tags.dart';

void main() {
  late AppDatabase db;
  late DriftTags tags;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tags = DriftTags(db);
  });

  tearDown(() => db.close());

  Future<String> idOf(String name) async =>
      (await tags.watchAll().first).singleWhere((t) => t.name == name).id;

  test('sub-tags are listed under their parent', () async {
    await tags.add('College');
    await tags.add('Home');
    await tags.add('Assignments', parentId: await idOf('College'));

    final rows = asTree(await tags.watchAll().first);

    expect(rows.map((r) => r.tag.name), ['College', 'Assignments', 'Home']);
    expect(rows.map((r) => r.depth), [0, 1, 0]);
  });

  test('a tag can be renamed', () async {
    await tags.add('Colege');
    await tags.rename(await idOf('Colege'), 'College');

    expect((await tags.watchAll().first).single.name, 'College');
  });

  test('a task can have several tags, removed and added again', () async {
    await tags.setTag('task1', 'a', true);
    await tags.setTag('task1', 'b', true);
    expect((await tags.watchTaskTags().first)['task1'], {'a', 'b'});

    await tags.setTag('task1', 'a', false);
    expect((await tags.watchTaskTags().first)['task1'], {'b'});

    await tags.setTag('task1', 'a', true);
    expect((await tags.watchTaskTags().first)['task1'], {'a', 'b'});
    expect(await db.select(db.taskTags).get(), hasLength(2));
  });

  test('deleting a tag also deletes its sub-tags only', () async {
    await tags.add('College');
    await tags.add('Home');
    await tags.add('Assignments', parentId: await idOf('College'));
    await tags.add('Maths', parentId: await idOf('Assignments'));

    await tags.delete(await idOf('College'));

    expect((await tags.watchAll().first).single.name, 'Home');
    expect(await db.select(db.tags).get(), hasLength(4));
  });
}
