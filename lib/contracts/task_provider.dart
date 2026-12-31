import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fake_tasks.dart';
import 'task_contract.dart';

/// Features read tasks through this provider.
/// It gives FakeTasks until the integrator overrides it in main.dart.
final taskContractProvider = Provider<TaskContract>((ref) => FakeTasks());
