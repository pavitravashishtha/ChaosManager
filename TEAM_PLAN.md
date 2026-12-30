# ChaosManager: Team Plan

Read with `PROJECT_CONTEXT.md` and `BUILD_GUIDE.md`.
Three friends build the features. You are the integrator.

## Who owns what

| Person | Features | Folders |
|---|---|---|
| Friend A | Tasks, tags, day/week/month views, goals, scheduler, team tasks and habits | `features/tasks/`, `features/scheduler/`, `features/teams/work/` |
| Friend B | Habits, levels, reports, themes, Android widget, Windows mini window | `features/habits/`, `shared/theme/`, `android/` |
| Friend C | Expenses, budgets, then accounts, friends, shared tasks, teams, fund | `features/expenses/`, `features/social/`, `features/teams/fund/` |
| You | Project setup, database, navigation, device sync, reviews, testing, releases | `main.dart`, `app/`, `data/`, `contracts/`, `features/sync/` |

All folders are inside `lib/`, except `android/`.

## Integration rules

1. A feature never imports another feature. It uses only `data/`, `contracts/` and `shared/`.
2. Only you merge changes to `data/`, `contracts/`, `main.dart` and `pubspec.yaml`. Friends ask through a pull request.
3. Each feature exposes one entry screen: `TasksScreen`, `HabitsScreen`, `ExpensesScreen`.
4. If something you need is not ready, use a fake version of its contract.

## Before anyone starts (you, days 1 to 3)

- Create the project and private GitHub repository.
- Add all offline tables: Tags, Tasks, TaskTags, Habits, Expenses, Budgets. Include `habitId` and `priority` on Tasks, and an empty-by-default `teamId` on Tasks, Habits and Expenses.
- Add navigation with three placeholder screens.
- Add the contracts below.

```dart
// lib/contracts/task_contract.dart
class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.done,
    this.date,
    this.habitId,
  });

  final String id;
  final String title;
  final bool done;
  final DateTime? date;
  final String? habitId;
}

abstract class TaskContract {
  Stream<List<TaskItem>> watchDay(DateTime day);
  Stream<List<TaskItem>> watchForHabit(String habitId);
  Future<void> add(String title, {DateTime? date, String? habitId});
  Future<void> setDone(String taskId, bool done);
}
```

Friend A writes the real version. Friend B uses a fake one until then. `add` must not create a second task for the same habit and day.

## Schedule (about 16 weeks, adjust to your college workload)

| Weeks | Friend A | Friend B | Friend C | Integration check |
|---|---|---|---|---|
| 1–2 | Tasks and tags | Habit screens, streak and level logic | Expense entry | All three screens open in one app |
| 3–4 | Day, week, month views and goals | Connect habits to real tasks | Budgets, projection, reports | Ticking a habit updates both places |
| 5–7 | Scheduler with tests | Themes, reports | Accounts and friends | Use the app daily and fix bugs |
| 8–10 | Task splitting, rescheduling | Widget and mini window | Shared tasks | Two users share a task (you start sync) |
| 11–14 | Team tasks, goals, habits | Team progress reports | Teams, roles, fund | A test team runs a small project |
| 15–16 | Bug fixes | Polish | Security checks | Release to friends |

Sync is the hardest part, so you own it from week 8. Teams starts only after accounts and shared tasks work.

## A task is finished when

- It runs on Windows and Android.
- Its logic has tests and `flutter test` passes.
- The latest `main` is merged in and `flutter analyze` shows no errors.
- One other person has reviewed it.

## Prompt each friend can give Claude

> Read PROJECT_CONTEXT.md and TEAM_PLAN.md. I am Friend [A/B/C]. Work only in my folders and follow the integration rules. Help me with this week's task, one small step at a time.
