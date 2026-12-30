# ChaosManager: Naming Conventions

Read with `PROJECT_CONTEXT.md`, `BUILD_GUIDE.md`, and `TEAM_PLAN.md`.
This fills in the "how" behind TEAM_PLAN's rule: *one branch per feature, merged through a pull request.*

## Branch names

Format: `<role>/<short-feature-description>`, where role is `a`, `b`, `c` (Friend A, B, C) or `integrator`.

```
a/scheduler-tests
b/habits-streaks
c/expenses-budget
integrator/sync-upload
```

- All lowercase, words separated by hyphens.
- Keep it to 2–4 words — just enough to know what's inside without opening it.
- One branch = one task from your weekly plan. Don't pile unrelated work into one branch.

## Commit messages

Format: `<scope>: <imperative sentence, no period>`

```
habits: add streak calculation
habits: fix duplicate task on day rollover
tasks: add week view
data: add Habits table and habitId column
```

- `<scope>` = the feature folder you're touching (`tasks`, `scheduler`, `habits`, `expenses`, `social`, `teams`, `sync`, `data`, `contracts`, `shared`, `app`, `android`, `docs`).
- Imperative mood: "add", "fix", "remove" — not "added" or "adding".
- One logical change per commit. Don't bundle "add streaks" with "fix typo in theme file."

## Pull request titles

Format: `[Milestone <N>] <short description>`

```
[Milestone 2] Habit streaks and levels
[Milestone 8] Android widget: show today's habits
```

PR description should answer, briefly:
- What does this change do?
- How did you test it? (Per TEAM_PLAN: must run on Windows + Android, `flutter test` passes, `flutter analyze` is clean.)

## Dart file & class names

This is standard Dart style, not project-specific, but worth stating so everyone's consistent:

- **Files:** `snake_case.dart` — e.g. `habits_screen.dart`, `task_contract.dart`
- **Test files:** go in `test/` and end in `_test.dart`, e.g. `habit_streak_test.dart`
- **Classes:** `PascalCase` — e.g. `HabitsScreen`, `TaskContract`
- **Variables/functions:** `camelCase` — e.g. `scheduledDate`, `watchForHabit()`

## A few hard rules (from TEAM_PLAN, repeated here so they're not missed)

- Every change goes through a pull request, even one line. Nobody pushes straight to `main`.
- Only the Integrator merges changes to `data/`, `contracts/`, `main.dart` and `pubspec.yaml`.
- A feature folder never imports another feature folder directly — only `data/`, `contracts/`, `shared/`.
- If you need something that isn't built yet, write a fake/stub version of its contract instead of waiting.
