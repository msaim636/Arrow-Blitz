import 'dart:math' as math;
import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Wrong move ticks once at contact and spends a heart after return',
      (tester) async {
    final pack = (await tester.runAsync(ShapePack.load))!;
    final c = ShapeController(pack.level(1));
    final cues = <ShapeCue>[];
    int spent = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ShapeBoard(
          controller: c, onCue: cues.add, onBlocked: (_) => spent++,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(cues, [ShapeCue.entry]);
    final rect = tester.getRect(find.byKey(const ValueKey('shape-grid')));
    final size = math.min(rect.width, rect.height) / 6.9;
    final spot = rect.center + Offset(.5, -1.5) * size; // Path 2, head at cell 9
    await tester.tapAt(spot);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 85));
    expect(cues.length, 1);
    await tester.pump(const Duration(milliseconds: 35));
    expect(cues, [ShapeCue.entry, ShapeCue.impact]);
    expect(spent, 0);
    await tester.tapAt(spot);
    await tester.pumpAndSettle();
    expect(cues.length, 2);
    expect(spent, 1);
    expect(c.isRed(2), true);
    expect(c.remaining, 10);
    c.reset();
    await tester.pumpAndSettle();
    expect(c.isRed(2), false);
    expect(cues.last, ShapeCue.entry);
    await tester.tapAt(spot);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    c.reset();
    await tester.pumpAndSettle();
    expect(spent, 1);
    expect(cues.where((c) => c == ShapeCue.impact), hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    c.dispose();
  });
}
