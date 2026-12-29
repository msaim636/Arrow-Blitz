import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:arrow_blitz/game/arrow_blitz_flame.dart';
import 'package:arrow_blitz/game/flame_board_view.dart';
import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Run on either revision with flutter test tool/board_benchmark_test.dart
/// Measures just local tap handling, update and draw-command recording.
/// Excludes Flutter layout, GPU, screen latency, storage and audio.
void main() {
  testWidgets('Level 286, 120 overlapping legal exits, 60 Hz simulation', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(390, 660));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final pack = (await t.runAsync(ShapePack.load))!;
    final board = ShapeController(pack.level(286));
    addTearDown(board.dispose);
    final game = ArrowBlitzFlameGame(controller: board);
    await t.pumpWidget(
      MaterialApp(
        home: FlameBoardView(
          controller: board,
          game: game,
          showControls: false,
        ),
      ),
    );
    await t.pumpAndSettle(const Duration(milliseconds: 16));
    final box = t.getRect(find.byKey(const ValueKey('flame-grid')));
    final b = board.level;
    final unit = math.min(box.width / (b.w + .9), box.height / (b.h + .9));
    final positions = [
      for (final a in b.paths)
        box.center +
            Offset(a.last % b.w + .5 - b.w / 2, a.last ~/ b.w + .5 - b.h / 2) *
                unit,
    ];
    final tapTimes = <int>[];
    final motionTimes = <int>[];
    final watch = Stopwatch();
    for (var pass = 0; pass < 8; pass++) {
      if (pass > 0) {
        board.reset();
        await t.pumpAndSettle(const Duration(milliseconds: 16));
      }
      for (var i = 0; i < 120; i++) {
        final pos = positions[board.moves.first];
        for (var frame = 0; frame < 4; frame++) {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          watch
            ..reset()
            ..start();
          if (frame == 0) game.handleBoardTap(pos - box.topLeft, pos);
          game.update(1 / 60);
          game.render(canvas);
          final picture = recorder.endRecording();
          watch.stop();
          picture.dispose();
          if (pass >= 2) {
            (frame == 0 ? tapTimes : motionTimes).add(
              watch.elapsedMicroseconds,
            );
          }
        }
      }
      expect(board.remaining, b.paths.length - 120);
    }
    for (final batch in {'tap': tapTimes, 'motion': motionTimes}.entries) {
      final list = batch.value..sort();
      debugPrint(
        '${batch.key} N=${list.length} median=${list[list.length ~/ 2]} us '
        'p95=${list[(list.length * .95).ceil() - 1]} us',
      );
    }
    await t.pumpWidget(const SizedBox());
  });
}
