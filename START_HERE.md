# Start here (no coding experience needed)

A "terminal" is a window where you type a command and press Enter.
In VS Code, open it from the menu: Terminal > New Terminal.
If anything shows red text, stop, copy all of it and paste it to Claude.

## 1. Install (allow a few hours, mostly downloading)
Follow Step 0 in BUILD_GUIDE.md. Also install GitHub Desktop.
You are done when `flutter doctor` shows ticks for Flutter, Android and Visual Studio.

## 2. Create the empty app
Make a folder `C:\dev`. In VS Code use File > Open Folder, choose it, open a terminal and type:

    flutter create --platforms=windows,android --org com.chaosmanager planner

The code folder is called `planner`. Keep that, because the code depends on it. The app is still ChaosManager.
To show that name on your phone, change `android:label` in `android/app/src/main/AndroidManifest.xml`.
For the Windows title bar, change `L"planner"` in `windows/runner/main.cpp`.

## 3. Add the starter kit
Unzip the kit. Copy everything inside it into `C:\dev\planner`.
Choose "Replace the files" when Windows asks.

## 4. Finish the setup
In VS Code open the folder `C:\dev\planner`. Run these one at a time:

    flutter pub add flutter_riverpod drift drift_flutter path_provider uuid
    flutter pub add dev:drift_dev dev:build_runner
    dart run build_runner build
    flutter analyze
    flutter test
    flutter run -d windows

Red lines in the database file are normal until the `build_runner` command finishes.
You should see an app with Tasks, Habits and Expenses. Press `q` in the terminal to close it.
Then plug in your phone, run `flutter run`, and pick the phone.

## 5. Share it on GitHub
1. In GitHub Desktop: File > Add local repository > choose `C:\dev\planner`.
2. Click "create a repository", then "Create repository".
3. Click "Publish repository" and keep "Keep this code private" ticked.
4. On github.com: your repository > Settings > Collaborators > add your three friends.

## 6. Tell your friends
Send them this message:

> Accept the GitHub invite. Do Step 0 of BUILD_GUIDE.md. Clone the repository with GitHub Desktop, then run `flutter pub get`, `dart run build_runner build` and `flutter run -d windows`. Read TEAM_PLAN.md and make your own branch before changing anything.

## Your job after that
When a friend opens a pull request, ask Claude to review it with you before you merge.
