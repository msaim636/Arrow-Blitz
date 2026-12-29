# ArrowBlitz delivery notes

The uploaded project already used Flame 1.38.2 for the campaign and Rapid Fire. The changes keep the existing game, route structure, Flutter menus, artwork and 300 campaign levels. The original upload is unchanged.

## Changes you can try

- Tap several free arrows in succession. Each starts moving promptly and can finish while other arrows are in flight. The renderer reuses geometry and caches groups of up to 24 resting arrows. A single ordinary move on Level 286 only rebuilds the affected group's drawing.
- Pan and pinch the board. Cancelled gestures do not consume a move or a heart. Hints can refresh an idle board.
- Pause during a Rapid Fire slide and resume. The mounted game keeps its position. The timed mode guards against duplicate bonuses and stale background work, and handles newly freed red arrows through the same animation system. Native builds can prepare the next board in a worker.
- Leave a campaign board during a slide and reopen it. Short bursts of moves share save writes. Leaving the route or backgrounding the app flushes pending progress. The development reset that could discard unlocked progress has been removed.

## Checks completed

Used Flutter 3.47.3 and Dart 3.13.3. Dependency resolution with the included lockfile succeeded on a clean project copy. Flutter analysis found no issues.

| Test suite | Passed | Coverage |
| --- | ---: | --- |
| Main game | 39 | Includes nine added regression tests for motion, input, pause, board changes, saving and loading |
| Campaign package | 10 | Replayed 39,230 legal moves across all 300 levels and tested alternative legal orders, blocked moves and restores |
| Optional Rapid pack | 3 | Checked 250 masks, 4,000 moves, shuffle and timing. The live generated mode has its own main-game tests |

A release web build succeeded. A mobile-sized Chromium run opened the mode selector, entered Rapid Fire, paused and resumed the same board, opened the tutorial, skipped to Level 1 and tapped a free arrow. The counter changed from 10 to 9. No page errors occurred during this run.

## Local board benchmark

The same test in tool/board_benchmark_test.dart ran on the original and updated code on one host. Level 286 starts with 253 arrows. Each pass sent 120 legal taps, four simulated frames apart at a 1/60 second step. Two warm-up passes were excluded, followed by six measured passes. All passes ended with 133 arrows remaining.

| Work per simulated frame | Samples | Original median | Updated median | Original p95 | Updated p95 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Tap, update and record drawing commands | 720 | 866 µs | 224 µs | 4,266 µs | 1,324 µs |
| Update and record between taps | 2,160 | 398 µs | 113 µs | 2,821 µs | 712 µs |

The test times the board code in the Flutter test environment. It excludes platform input delivery, layout, GPU rendering, display, storage and audio. Host load affects the results. Use a physical phone in profile mode to measure frame times and perceived responsiveness.

## Android and packaging

The Android build stopped because no Android SDK was installed on the test host. The ZIP contains source. APK size, Android installation, on-device audio, haptics and frame pacing remain unverified. The included Antigravity instructions describe those next checks. The existing local debug signing setup is for testing. Preserve the installed app and save data if a signing conflict occurs.

The archive omits local SDK paths, build output, IDE state, separate package examples and reference material. The main app's runtime assets and local packages are retained. A smaller source archive does not establish a smaller installed app.
