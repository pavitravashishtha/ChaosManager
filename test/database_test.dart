import 'package:chaos_manager/data/database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

void main() {
  test('AppDatabase inserts and reads a Tag row', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final id = const Uuid().v4();
    await db.into(db.tags).insert(
          TagsCompanion.insert(
            id: id,
            name: 'Food',
            parentId: const Value.absent(),
          ),
        );

    final rows = await db.select(db.tags).get();
    expect(rows, hasLength(1));
    expect(rows.first.id, id);
    expect(rows.first.name, 'Food');
    expect(rows.first.parentId, isNull);
  });
}
