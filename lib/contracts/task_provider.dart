import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'task_contract.dart';

/// Features read tasks through this provider.
/// Must be overridden in `main.dart` (or in tests).
final taskContractProvider = Provider<TaskContract>(
  (ref) => throw UnimplementedError(
    'taskContractProvider must be overridden in ProviderScope',
  ),
);
