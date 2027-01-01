# ChaosManager: Project Context

**Name:** ChaosManager. Earlier working names: LTPMTL Planner and LIFE OS.
**Status:** Planning. No code written yet.
**Platforms:** Windows and Android first. Other platforms later.

## For Claude (or any AI assistant)
- Read this whole file before suggesting code or design changes.
- Follow the decisions under "Stack" and "Rules". If you think one is wrong, say why before changing it.
- Build only the current milestone. Do not add later features early.
- Write small, readable steps. The team may be new to Flutter.
- Check current package documentation before relying on an API.

## What we are building
A personal planner for us and our friends that combines **tasks, habits and expenses**.
Core idea: plan better, stay consistent, spend wisely, without burnout.

## Features

### Tasks
- Title, description, priority, start date, deadline, estimated and actual time, status, dependencies.
- Nested tags, e.g. College > Assignments. A task can have several tags.
- Daily, weekly, monthly and all-tasks views, with goals for day, week and month.
- Large tasks split into editable subtasks and spread over days and weeks.
- Friends can be attached to a task. It appears in their task list too.

### Scheduling
- Proposes a schedule. The user approves, edits or rejects it. It never silently changes an approved plan.
- Respects deadlines, priorities, dependencies, free hours, rest days and breaks.
- Reschedules unfinished work across the remaining days, not just to tomorrow.
- Warns when the work does not fit, and suggests a later deadline or smaller scope.

### Habits
- Recurring activities (daily, weekly or custom days) with rest days and reminders.
- Each due habit appears as a task. Ticking it in either place completes both.
- Streaks, heatmap, consistency reports, and a level per habit.
- Levels come from total completions, so one missed day does not erase progress.

### Expenses
- Very fast entry using tags and quick shortcuts.
- Monthly budget, overall and per tag.
- Spending rate, month-end projection, over and under budget warnings, reports.
- Shared expenses and settlements come later.

### Collaboration
- Friend requests, shared tasks, individual assignments, later group projects.
- One shared deadline, but each person has a private schedule.

### Teams (group projects)
- A team has a name, members and roles (owner, treasurer, member).
- It has its own tasks, goals, scheduling, habits and expenses, plus milestones and progress. Comments and attachments come later.
- Team tasks assigned to me appear in my personal list. Team habits are ticked by each member separately.
- The scheduler proposes work for each member. It never exposes anyone's private schedule to the team.
- **Fund:** records member contributions and project spending. Balance = contributions minus spending.
- The fund only keeps records. It does not hold or transfer real money.
- Only the owner or treasurer adds fund entries. All members can see them.
- Fund entries are never edited or deleted. A mistake is fixed with a reversing entry.
- Team spending does not count in personal budgets. A member's own contribution does, as a personal expense.

### Experience
- Fun, gamified UI with themes (Midnight, Minimal, Aurora, Paper, Arcade).
- Android home screen widget. Windows mini window that stays on top.
- Sync across a user's devices.

## Stack
| Area | Choice |
|---|---|
| App | Flutter (Dart), one codebase |
| State | Riverpod |
| Local database | SQLite through Drift |
| Accounts, sharing, sync | Supabase (added at milestone 4) |
| Android widget | home_widget plus native Android code |
| Windows mini window | window_manager (home_widget does not support Windows) |

## Rules
1. **Local first.** The app works fully offline, except friend features and sync.
2. **Private by default.** Friends see only what is explicitly shared. Team data is stored on the server and visible to all members of that team, and no one else.
3. Personal data that syncs is encrypted on the device first.
4. Every record has a UUID, `updatedAt` (UTC) and a `deleted` flag.
5. Money is stored as whole paise (integer), never as a decimal.
6. One completion record per habit per day.
7. No AI is required for the first version of scheduling.

## Data model
- **Tag**: name, parentId
- **Task**: title, parentId, habitId, scheduledDate, deadline, estimateMinutes, goalPeriod, done
- **TaskTag**: taskId, tagId
- **Habit**: name, repeat rule, target, start and end dates
- **Expense**: amountPaise, tagId, date, note, payment method, isFixedCost
- **Budget**: month, tagId (empty means overall), limitPaise
- **Share** (later): taskId, userId, status
- **Team**: name
- **TeamMember**: teamId, userId, role
- **FundEntry**: teamId, userId, type (contribution or spend), amountPaise, date, note
- Team tasks, habits and expenses carry a `teamId` (empty means personal).

## Milestones
1. Tags, tasks and views (offline)
2. Habits
3. Expenses and budgets
4. Accounts, friends, shared tasks
5. Scheduler
6. Device sync and backup
7. Teams and project fund
8. Widgets, themes, gamification
9. Testing and release to friends

## Open questions
- How is an encryption key moved to a user's second device, and recovered if lost?
- If two devices edit the same record offline, is "latest edit wins" enough?
- Who on the team owns which milestone?

- **FixedSlot**: title, weekday, startMinute, endMinute
- Task also has startMinute (optional)