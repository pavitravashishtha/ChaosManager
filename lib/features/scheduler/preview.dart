import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'scheduler_screen.dart';

/// Opens only the scheduler, until it is connected to the app:
/// flutter run -d windows -t lib/features/scheduler/preview.dart
void main() {
  runApp(
    ProviderScope(
      child: MaterialApp(
        theme: ThemeData.dark(),
        home: const SchedulerScreen(),
      ),
    ),
  );
}
