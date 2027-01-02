import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_theme.dart';
import 'coffee_theme.dart';

/// The selectable theme palettes. Light/dark still follows `themeMode`.
enum AppThemePalette {
  indigo,
  coffee;

  ThemeData get light => switch (this) {
        AppThemePalette.indigo => AppTheme.light,
        AppThemePalette.coffee => CoffeeTheme.light,
      };

  ThemeData get dark => switch (this) {
        AppThemePalette.indigo => AppTheme.dark,
        AppThemePalette.coffee => CoffeeTheme.dark,
      };
}

class AppThemePaletteNotifier extends Notifier<AppThemePalette> {
  @override
  AppThemePalette build() => AppThemePalette.indigo;

  void select(AppThemePalette palette) => state = palette;
}

/// The chosen palette. Defaults to indigo, so nothing changes until a picker
/// calls `select`. It is not saved between launches yet.
final appThemePaletteProvider =
    NotifierProvider<AppThemePaletteNotifier, AppThemePalette>(
  AppThemePaletteNotifier.new,
);
