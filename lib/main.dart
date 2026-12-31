import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'contracts/fake_tasks.dart';
import 'contracts/task_provider.dart';

void main() {
  runApp(
    ProviderScope(
      overrides: [
        taskContractProvider.overrideWith((ref) => FakeTasks()),
      ],
      child: const PlannerApp(),
    ),
  );
}
