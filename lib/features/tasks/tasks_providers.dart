import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contracts/task_contract.dart';
import '../../data/database.dart';
import '../../data/database_provider.dart';
import 'drift_tags.dart';
import 'drift_tasks.dart';

/// The real tasks, using the app's shared database.
final driftTasksProvider = Provider<DriftTasks>(
  (ref) => DriftTasks(ref.watch(databaseProvider)),
);

/// The list on the Tasks screen. It updates when the database changes.
final allTasksProvider = StreamProvider<List<TaskItem>>(
  (ref) => ref.watch(driftTasksProvider).watchAll(),
);

final driftTagsProvider = Provider<DriftTags>(
  (ref) => DriftTags(ref.watch(databaseProvider)),
);

final allTagsProvider = StreamProvider<List<Tag>>(
  (ref) => ref.watch(driftTagsProvider).watchAll(),
);

/// The tag ids on one task.
final taskTagIdsProvider =
    StreamProvider.autoDispose.family<Set<String>, String>(
  (ref, taskId) => ref.watch(driftTagsProvider).watchTagsOf(taskId),
);

/// The tasks on one day.
final dayTasksProvider =
    StreamProvider.autoDispose.family<List<TaskItem>, DateTime>(
  (ref, day) => ref.watch(driftTasksProvider).watchDay(day),
);
