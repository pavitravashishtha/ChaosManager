import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database.dart';

/// The one shared database. Features read it through this provider.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
