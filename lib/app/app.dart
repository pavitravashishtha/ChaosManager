import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shared/theme/app_theme_palette.dart';
import 'home_shell.dart';

class PlannerApp extends ConsumerWidget {
  const PlannerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = ref.watch(appThemePaletteProvider);
    return MaterialApp(
      title: 'ChaosManager',
      theme: palette.light,
      darkTheme: palette.dark,
      home: const HomeShell(),
    );
  }
}
