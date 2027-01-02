import 'package:flutter/material.dart';

import '../features/expenses/expenses_screen.dart';
import '../features/habits/habits_screen.dart';
import '../features/tasks/tasks_screen.dart';
import '../features/scheduler/day_plan_screen.dart';

/// Navigation: bottom bar on phones, side rail on wide windows.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _screens = [
    TasksScreen(),
    HabitsScreen(),
    ExpensesScreen(),
    DayPlanScreen(),
  ];
  static const _labels = ['Tasks', 'Habits', 'Expenses', 'Plan'];
  static const _icons = [
    Icons.check_circle,
    Icons.repeat,
    Icons.wallet,
    Icons.calendar_today,
  ];

  void _select(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 600;
    final body = IndexedStack(index: _index, children: _screens);

    return Scaffold(
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: _index,
                    onDestinationSelected: _select,
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (var i = 0; i < _labels.length; i++)
                        NavigationRailDestination(
                          icon: Icon(_icons[i]),
                          label: Text(_labels[i]),
                        ),
                    ],
                  ),
                  Expanded(child: body),
                ],
              )
            : body,
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _select,
              destinations: [
                for (var i = 0; i < _labels.length; i++)
                  NavigationDestination(
                    icon: Icon(_icons[i]),
                    label: _labels[i],
                  ),
              ],
            ),
    );
  }
}
