import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contracts/task_contract.dart';
import '../../data/database_provider.dart';
import 'drift_tasks.dart';

/// The real tasks, using the app's shared database.
final driftTasksProvider = Provider<DriftTasks>(
  (ref) => DriftTasks(ref.watch(databaseProvider)),
);

/// The list on the Tasks screen. It updates when the database changes.
final allTasksProvider = StreamProvider<List<TaskItem>>(
  (ref) => ref.watch(driftTasksProvider).watchAll(),
);
