import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'contracts/task_provider.dart';
import 'data/database_provider.dart';
import 'features/tasks/drift_tasks.dart';

void main() {
  runApp(
    ProviderScope(
      overrides: [
        taskContractProvider.overrideWith(
          (ref) => DriftTasks(ref.watch(databaseProvider)),
        ),
      ],
      child: const PlannerApp(),
    ),
  );
}
