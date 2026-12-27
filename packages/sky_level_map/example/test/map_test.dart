import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sky_level_map/sky_level_map.dart';
import 'package:sky_level_map_example/main.dart';

Finder keyed(String id) => find.byKey(ValueKey('sky-$id'));
Finder level(int n) => keyed('level-$n');

void setSize(WidgetTester tester, [Size size = const Size(390, 844)]) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Widget host(int current,
        {int? total = 100,
        bool done = false,
        bool hideNav = false,
        bool reduced = false,
        EdgeInsets padding = EdgeInsets.zero,
        ValueChanged<int>? onPlay,
        List<String>? tabs}) =>
    MaterialApp(
        home: Builder(
            builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(padding: padding, disableAnimations: reduced),
                child: SkyLevelMap(
                  currentLevel: current,
                  totalLevels: total,
                  showNavigation: !hideNav,
                  isComplete: done,
                  onPlay: onPlay ?? (_) {},
                  onMain: () => tabs?.add('main'),
                  onDaily: () => tabs?.add('daily'),
                  onMe: () => tabs?.add('me'),
                ))));

void checkVisible(int start, int end) {
  for (int i = start; i <= end; i++) {
    expect(level(i), findsOneWidget);
  }
  expect(level(start - 1), findsNothing);
  expect(level(end + 1), findsNothing);
}

void main() {
  testWidgets('reference positions and header removal', (tester) async {
    setSize(tester, const Size(841, 1870));
    await tester.pumpWidget(host(5));
    checkVisible(5, 10);
    const centers = [
      Offset(378, 1276),
      Offset(517, 1002),
      Offset(572, 801),
      Offset(400, 607),
      Offset(262, 405),
      Offset(420, 213)
    ];
    for (int i = 0; i < 6; i++) {
      expect(
          (tester.getCenter(level(i + 5)) - centers[i]).distance, lessThan(1));
    }
    expect(tester.getCenter(keyed('play')).dy, closeTo(1527, 1));
    expect(find.textContaining('December'), findsNothing);
    expect(find.textContaining('Daily Challenge'), findsNothing);
    expect(keyed('daily'), findsOneWidget);
  });
  testWidgets(
      'play and active tile launch the current game without awarding wins',
      (tester) async {
    setSize(tester);
    final plays = <int>[];
    final tabs = <String>[];
    await tester.pumpWidget(host(5, onPlay: plays.add, tabs: tabs));
    for (final target in [
      level(6),
      level(5),
      keyed('play'),
      keyed('daily'),
      keyed('me'),
      keyed('main')
    ]) {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    expect(plays, [5, 5]);
    expect(tabs, ['daily', 'me', 'main']);
    checkVisible(5, 10);
  });
  testWidgets(
      'a verified win moves one step with a steady footer and no code cap at 10',
      (tester) async {
    setSize(tester);
    await tester.pumpWidget(host(5));
    final before = tester.getCenter(level(6)).dy;
    final footer = tester.getCenter(keyed('play'));
    await tester.pumpWidget(host(6));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getCenter(level(6)).dy, greaterThan(before));
    expect(tester.getCenter(keyed('play')), footer);
    await tester.pumpAndSettle();
    checkVisible(6, 11);
    await tester.pumpWidget(host(10));
    await tester.pumpAndSettle();
    checkVisible(10, 15);
    await tester.pumpWidget(host(11));
    await tester.pumpAndSettle();
    checkVisible(11, 16);
    expect(find.text('Level 11'), findsWidgets);
  });
  testWidgets('finite end and final replay do not produce a phantom level',
      (tester) async {
    setSize(tester);
    final logs = <int>[];
    for (int i = 98; i <= 100; i++) {
      await tester.pumpWidget(host(i, onPlay: logs.add));
      await tester.pumpAndSettle();
      checkVisible(i, 100);
    }
    await tester.pumpWidget(host(100, done: true, onPlay: logs.add));
    expect(find.text('Replay'), findsWidgets);
    await tester.tap(keyed('play'));
    expect(logs, [100]);
    await tester.pumpWidget(host(1, total: 1));
    await tester.pumpAndSettle();
    checkVisible(1, 1);
  });
  testWidgets('open-ended game, restored progress and varying lengths',
      (tester) async {
    setSize(tester);
    await tester.pumpWidget(host(1, total: null));
    checkVisible(1, 6);
    await tester.pumpWidget(host(999, total: null));
    await tester.pumpAndSettle();
    checkVisible(999, 1004);
    await tester.pumpWidget(host(999999, total: null));
    await tester.pumpAndSettle();
    checkVisible(999999, 1000004);
    await tester.pumpWidget(host(20, total: 23));
    await tester.pumpAndSettle();
    checkVisible(20, 23);
    expect(tester.takeException(), isNull);
  });
  testWidgets('short and tall phones, safe areas and tablets stay in bounds',
      (tester) async {
    setSize(tester);
    const padding = EdgeInsets.only(top: 33, bottom: 24);
    for (final s in const [
      Size(320, 568),
      Size(360, 640),
      Size(393, 852),
      Size(430, 932),
      Size(768, 1024),
      Size(812, 375)
    ]) {
      tester.view.physicalSize = s;
      await tester.pumpWidget(host(999, total: 1010, padding: padding));
      await tester.pumpAndSettle();
      final play = tester.getRect(keyed('play'));
      expect(play.top, greaterThan(tester.getRect(level(999)).bottom));
      expect(play.bottom, lessThan(tester.getRect(keyed('daily')).top));
      expect(tester.getRect(level(1004)).top, greaterThan(padding.top));
      expect(tester.getRect(keyed('daily')).bottom,
          lessThanOrEqualTo(s.height - padding.bottom + .01));
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets('the host may own the footer and request reduced motion',
      (tester) async {
    setSize(tester);
    await tester.pumpWidget(host(5, hideNav: true, reduced: true));
    await tester.pumpWidget(host(6, hideNav: true, reduced: true));
    checkVisible(6, 11);
    expect(keyed('daily'), findsNothing);
    expect(keyed('play'), findsOneWidget);
  });
  testWidgets('a cancelled round keeps progress and a win advances once',
      (tester) async {
    setSize(tester);
    await tester.pumpWidget(const MaterialApp(home: MapDemo()));
    await tester.tap(keyed('play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    checkVisible(5, 10);
    await tester.tap(level(5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simulate win'));
    await tester.pumpAndSettle();
    checkVisible(6, 11);
  });
}
