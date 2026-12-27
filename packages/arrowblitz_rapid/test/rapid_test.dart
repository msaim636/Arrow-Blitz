import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:arrowblitz_rapid/arrowblitz_rapid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pack = RapidPack.decode(File('assets/rapid.json').readAsStringSync());
  final orders =
      jsonDecode(File('dev/solutions.json').readAsStringSync()) as List;
  test('250 distinct masks and 4,000 legal moves', () {
    expect(pack.levels.length, 250);
    final masks = <String>{};
    int total = 0;
    for (final b in pack.levels) {
      expect(
        masks.add('${b.w}/${b.mask.replaceAll(RegExp("[1-4]"), "1")}'),
        isTrue,
      );
      final p = RapidController(b);
      expect(p.remaining, 16);
      expect(p.moves.length, inInclusiveRange(4, 6));
      final blocked = List.generate(
        16,
        (i) => i,
      ).firstWhere((i) => !p.isFree(i));
      expect(p.tryArrow(blocked), RapidMove.blocked);
      expect(p.remaining, 16);
      for (final int id in orders[b.id - 1]) {
        final result = p.remaining == 1 ? RapidMove.cleared : RapidMove.removed;
        expect(p.tryArrow(id), result);
        expect(p.tryArrow(id), RapidMove.ignored);
        total++;
      }
      expect(p.cleared, isTrue);
      p.dispose();
    }
    expect(total, 4000);
    expect(() => pack.level(0), throwsRangeError);
    expect(() => pack.level(251), throwsRangeError);
  });
  test('Shuffle, cycle and random legal orders', () {
    final deck = RapidDeck(pack, random: Random(44))..reset(firstId: 250);
    final random = Random(7);
    final seen = <int>{};
    int last = -1;
    for (int i = 0; i < 250; i++) {
      final b = deck.next();
      last = b.id;
      if (i == 0) expect(last, 250);
      expect(seen.add(last), isTrue);
      final c = RapidController(b);
      while (!c.cleared) {
        final legal = c.moves.toList();
        expect(legal, isNotEmpty);
        c.tryArrow(legal[random.nextInt(legal.length)]);
      }
      c.dispose();
    }
    expect(deck.next().id, isNot(last));
  });
  test(
    'Pause, exact time limit, one result, immediate count and no timer reset',
    () {
      var elapsed = Duration.zero;
      final results = <int>[];
      final r = RapidRound(
        pack,
        monotonicNow: () => elapsed,
        onFinished: results.add,
      );
      r.start(firstId: 1);
      elapsed = const Duration(seconds: 11);
      r.pause();
      expect(r.seconds, 49);
      expect(r.tap(orders[0][0]), RapidMove.ignored);
      elapsed = const Duration(seconds: 51);
      r.resume();
      elapsed = const Duration(milliseconds: 99999);
      for (final int k in orders[0]) {
        r.tap(k);
      }
      expect(r.score, 1);
      expect(r.seconds, 1);
      expect(r.puzzle.remaining, 16);
      expect(r.puzzle.level.id, isNot(1));
      elapsed = const Duration(seconds: 100);
      expect(r.tap(r.puzzle.moves.first), RapidMove.ignored);
      expect(r.status, RapidStatus.finished);
      expect(r.seconds, 0);
      expect(r.tap(0), RapidMove.ignored);
      expect(results, [1]);
      r.start(firstId: 250);
      expect(r.score, 0);
      expect(r.seconds, 60);
      for (final int k in (orders[249] as List).take(15)) {
        r.tap(k);
      }
      elapsed += RapidRound.limit;
      expect(r.tap(orders[249].last), RapidMove.ignored);
      expect(results, [1, 0]);
      r.dispose();
    },
  );
}
