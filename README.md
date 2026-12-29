# ArrowBlitz

This is the playable Flutter project. Open the directory containing this README and the root pubspec.yaml. The game entry point is lib/main.dart. The packages directory contains dependencies and test fixtures.

## Run on Android

Extract the whole ZIP into a fresh directory. Use a Flutter SDK with Dart 3.13.3 or newer within the declared constraints. The verified SDK here is Flutter 3.47.3 with Dart 3.13.3. Keep the included lockfile. Make sure the Android SDK is installed and USB debugging is enabled on your test phone.

```sh
flutter doctor -v
flutter pub get
flutter devices
flutter run --profile -d ANDROID_DEVICE_ID
```

Replace ANDROID_DEVICE_ID with the identifier printed by flutter devices. Use profile mode for measurements and release mode for normal play.

```sh
flutter run --release -d ANDROID_DEVICE_ID
flutter build apk --release --split-per-abi
```

The output directory is build/app/outputs/flutter-apk/. Match the APK architecture to the phone. The existing project uses com.example.arrow_blitz and local debug signing for release testing. Keep the same signing key when updating an existing installation. If Android flags a signature mismatch, preserve the installed app and its data. A production store release needs a separate signing decision.

## Antigravity

Paste the contents of Antigravity-Run-ArrowBlitz.txt into Antigravity after opening this folder. The prompt covers the Android run, profiling checklist and APK handoff. For a local browser fallback, run `flutter run -d chrome --release`.

## Checks

```sh
flutter analyze
flutter test --reporter expanded
flutter test tool/board_benchmark_test.dart --reporter expanded
```

Run `flutter pub get` followed by `flutter test` from each of packages/arrowblitz_shapes and packages/arrowblitz_rapid for the offline pack tests. VERIFICATION.md explains the performance checks and their limits.

## Project map

- lib/game/arrow_blitz_flame.dart runs both boards. It handles input after gesture recognition, the entry wave, movement, impact, hints, score labels and clear effects.
- lib/game/flame_board_view.dart hosts the stable GameWidget and handles transforms, lifecycle and gestures.
- lib/screens/levels/levels_screen.dart owns campaign snapshots and HUD updates.
- lib/screens/rapid/rapid_screen.dart keeps the game mounted while paused. lib/logic/game_providers.dart manages the clock, bonus time, board preparation and high scores.
- packages/arrowblitz_shapes contains the original 300-level pack and collision rules. packages/arrowblitz_ui and packages/sky_level_map contain the original menus and map. The live Rapid game uses the progressive generator. The separate 250-board pack is retained for compatibility.
