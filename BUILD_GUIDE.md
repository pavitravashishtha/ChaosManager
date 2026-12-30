# ChaosManager: Build Guide (Windows + Android)

Do the steps in order. Do not start a step until the previous one passes its "Done when" check.

## Step 0: Set up your PC

1. Install **Git** and **VS Code** (add the Flutter extension).
2. Install the **Flutter SDK** (stable) from flutter.dev and add `flutter\bin` to PATH.
3. Install **Android Studio**. In SDK Manager, add the latest SDK platform and Command-line Tools.
4. Install **Visual Studio Community** (not VS Code) with the **Desktop development with C++** workload.
5. Turn on Windows Developer Mode: run `start ms-settings:developers`.
6. Run:

```
flutter doctor
flutter doctor --android-licenses
```

7. On your phone, enable Developer options and USB debugging.

**Done when:** `flutter doctor` shows no errors for Android and Windows.

## Step 1: Create the project

```
flutter create --platforms=windows,android --org com.yourteam planner
cd planner
flutter pub add flutter_riverpod drift drift_flutter path_provider uuid
flutter pub add dev:drift_dev dev:build_runner
git init
git add .
git commit -m "Initial project"
flutter run -d windows
```

Put `PROJECT_CONTEXT.md` in the project root. Claude Code users can add a `CLAUDE.md` containing the line `@PROJECT_CONTEXT.md`. Push to a private GitHub repository.

Folder layout:

```
lib/
  main.dart
  data/        database
  features/
    tasks/
    habits/
    expenses/
  shared/      theme, common widgets
```

**Done when:** the sample app runs on both Windows and your phone.

## Step 2: Database

Create `lib/data/database.dart`:

```dart
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

part 'database.g.dart';

mixin SyncColumns on Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class Tags extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get parentId => text().nullable()();
}

class Tasks extends Table with SyncColumns {
  TextColumn get title => text()();
  TextColumn get parentId => text().nullable()();
  DateTimeColumn get scheduledDate => dateTime().nullable()();
  DateTimeColumn get deadline => dateTime().nullable()();
  IntColumn get estimateMinutes => integer().nullable()();
  TextColumn get goalPeriod => text().withDefault(const Constant('day'))();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
}

class TaskTags extends Table {
  TextColumn get taskId => text()();
  TextColumn get tagId => text()();

  @override
  Set<Column> get primaryKey => {taskId, tagId};
}

@DriftDatabase(tables: [Tags, Tasks, TaskTags])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'planner'));

  @override
  int get schemaVersion => 1;
}
```

Then run `dart run build_runner build`.

Set `updatedAt` again on every edit. When you add tables later, raise `schemaVersion` and write a migration, or existing installs will break.

**Done when:** you can save a task, restart the app and still see it.

## Step 3: Tags and tasks (milestone 1)

Build in this order:
1. Add, edit and delete a task.
2. Tags with sub-tags (a tree using `parentId`).
3. Today view.
4. Week and month views.
5. Daily, weekly and monthly goals, with subtasks and progress.

Use a bottom bar on narrow screens and a side rail on wide ones.

**Done when:** you have used it for your real tasks for one week.

## Step 4: Habits (milestone 2)

1. Add a `Habits` table, and `habitId` to `Tasks`.
2. Make (`habitId`, `scheduledDate`) unique. Store the date as midnight so duplicates are caught.
3. On app start and when the day changes, create the tasks for habits due today.
4. The habit screen reads those same tasks, so completion stays in one place.
5. Add streaks, a heatmap and levels (7, 21, 50 and 100 completions for levels 2 to 5).

**Done when:** ticking a habit in Today updates the habit screen, with no duplicates after restarting.

## Step 5: Expenses (milestone 3)

1. Add `Expenses` and `Budgets` tables.
2. Quick entry: type amount, tap tag, save.
3. Projection = spent so far ÷ days passed × days in month.
4. Treat rent and other fixed costs separately, and label early-month projections as rough.

**Done when:** adding an expense takes under 5 seconds and totals match your own records.

## Step 6: Accounts and friends (milestone 4)

1. Create a Supabase project and run `flutter pub add supabase_flutter`.
2. Add sign-up, login and friend requests.
3. Create tables only for profiles, friendships, shared tasks and participants.
4. Turn on **Row Level Security** for every table, so only participants can read a shared task.
5. Never put the `service_role` key in the app.

**Done when:** two accounts can share a task, and a third account cannot see it.

## Step 7: Scheduler (milestone 5)

Write it as plain Dart, separate from the screens, so it is easy to test.

```
sort unfinished tasks by deadline, then priority
for each task whose dependencies are planned:
    while it has unplanned minutes:
        pick the least loaded day before the deadline
        (skip rest days and days at 65% of free time)
        add a session of up to 60 minutes
    if no day has room: report a warning
show the proposal; save only if approved
```

**Done when:** tests pass for normal, overloaded, rest-day and past-deadline cases.

## Step 8: Sync (milestone 6)

1. Upload records changed since the last sync, then download newer ones.
2. Sync deletions using the `deleted` flag.
3. Encrypt personal records before upload. Decide on key recovery first.
4. Start with "latest edit wins" and test with both devices offline.

**Done when:** offline edits on phone and PC appear on both after reconnecting.

## Step 9: Teams and fund (milestone 7)

1. Create server tables for teams, members, team tasks, team habits, team expenses and fund entries.
2. Add Row Level Security so only members can read a team, and only the owner or treasurer can add fund entries.
3. Reuse the task, habit and expense screens, filtered by `teamId`. Move reusable parts to `shared/`.
4. Build the fund screen: contributions, spending and balance. Allow new entries and reversals only.

**Done when:** members see the same balance, a normal member cannot add entries, and an outsider sees nothing.

## Step 10: Widgets and polish (milestone 8)

- **Android:** use `home_widget`. The widget layout itself is written in native Android code.
- **Windows:** use `window_manager` for a small always-on-top Today window.
- Add themes, animations and reminders.

## Step 11: Share with friends (milestone 9)

**Android**
1. Create a signing key first (see "Build and release an Android app" on flutter.dev). Back it up and keep it out of Git.
2. Run `flutter build apk --release`.
3. Share `build/app/outputs/flutter-apk/app-release.apk`.

Google is introducing developer verification for apps installed outside the Play Store. Check the current rules for India before you distribute.

**Windows**
1. Run `flutter build windows --release`.
2. Zip the **whole** `build\windows\x64\runner\Release` folder, not only the `.exe`.

## Working as a team

- One branch per feature, merged through a pull request.
- Only one person changes the database schema at a time.
- Give Claude one small task at a time, for example:

> Read PROJECT_CONTEXT.md. We are on milestone 1. Build the add-task screen using the existing database. Explain how to test it.
