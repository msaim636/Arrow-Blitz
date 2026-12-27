import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arrowblitz_rapid/arrowblitz_rapid.dart';
import 'package:rapid_playground/main.dart';

void main() {
  testWidgets(
    'The live Sky screen counts one board, swaps to the next and supports pause',
    (t) async {
      final pack = (await t.runAsync(RapidPack.load))!;
      await t.binding.setSurfaceSize(const Size(330, 600));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(home: RapidPreview(pack: pack)));
      await t.pump();
      expect(find.text('Fox'), findsOneWidget);
      await t.tap(find.text('Play 60s'));
      await t.pump();
      expect(find.text('16 arrows left'), findsOneWidget);
      final key = find.byKey(const ValueKey('rapid-grid'));
      final ctrl = t.widget<RapidBoard>(find.byType(RapidBoard)).controller;
      final r = t.getRect(key), b = ctrl.level;
      final cell = math.min(r.width / (b.w + .9), r.height / (b.h + .9));
      Future<void> hit(int k) async {
        final p = b.paths[k].first;
        final loc =
            r.center +
            Offset(
              (p % b.w + .5 - b.w / 2) * cell,
              (p ~/ b.w + .5 - b.h / 2) * cell,
            );
        await t.tapAt(loc);
        await t.pump(const Duration(milliseconds: 45));
      }

      await hit(List.generate(16, (i) => i).firstWhere((i) => !ctrl.isFree(i)));
      expect(ctrl.remaining, 16);
      for (int i = 0; i < 16; i++) {
        await hit(ctrl.moves.first);
      }
      await t.pump();
      expect(
        t.widget<RapidBoard>(find.byType(RapidBoard)).controller.level.id,
        isNot(1),
      );
      expect(find.text('16 arrows left'), findsOneWidget);
      await t.tap(find.text('Pause'));
      await t.pump();
      expect(find.text('1 cleared'), findsOneWidget);
      await t.tap(find.text('Resume'));
      await t.pump();
      expect(find.byType(RapidBoard), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('All 250 boards fit a phone and paint correctly', (t) async {
    final pack = (await t.runAsync(RapidPack.load))!;
    await t.binding.setSurfaceSize(const Size(320, 470));
    addTearDown(() => t.binding.setSurfaceSize(null));
    for (final level in pack.levels) {
      final puzzle = RapidController(level);
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RapidBoard(controller: puzzle, night: level.id.isEven),
        ),
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      puzzle.dispose();
    }
  });
}
