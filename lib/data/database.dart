import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

/// Minimal Tags table so expenses can reference real tags via `tagId`.
class Tags extends Table {
  /// Unique identifier (UUID) for the tag.
  TextColumn get id => text()();

  /// Human-readable tag name.
  TextColumn get name => text()();

  /// Optional parent tag ID for hierarchical tags.
  TextColumn get parentId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Minimal local Drift database for ChaosManager development.
@DriftDatabase(tables: [Tags])
class AppDatabase extends _$AppDatabase {
  /// Opens the local database, optionally using a custom [executor] for tests.
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File('${dbFolder.path}/chaos_manager.sqlite');
    return NativeDatabase.createInBackground(file);
  });
}
