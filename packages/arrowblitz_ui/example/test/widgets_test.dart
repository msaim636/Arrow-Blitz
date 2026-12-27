import 'package:arrowblitz_preview/main.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder control(String id) => find.byKey(ValueKey('ab-$id'));
Future<void> press(WidgetTester tester, String id) async {
  await tester.tap(control(id));
  await tester.pumpAndSettle();
}

void device(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

void main() {
  ArrowBlitzTab selected(WidgetTester tester) => tester
      .widget<ArrowBlitzBottomBar>(find.byType(ArrowBlitzBottomBar))
      .selected;
  testWidgets('Play and Mode open one Modes tab and the board hides the bar',
      (tester) async {
    device(tester);
    await tester.pumpWidget(const MaterialApp(home: ArrowDemo()));
    expect(selected(tester), ArrowBlitzTab.home);
    expect(control('levels'), findsNothing);
    expect(control('rapid'), findsNothing);
    expect(find.textContaining('Rapid'), findsNothing);
    expect(find.textContaining('Levels'), findsNothing);
    await press(tester, 'play');
    expect(selected(tester), ArrowBlitzTab.mode);
    expect(control('play'), findsNothing);
    expect(find.byType(ArrowBlitzModes), findsOneWidget);
    await press(tester, 'levels');
    expect(find.byType(ArrowBlitzGame), findsOneWidget);
    expect(find.byType(ArrowBlitzBottomBar), findsNothing);
    await press(tester, 'back');
    expect(find.byType(ArrowBlitzModes), findsOneWidget);
    expect(selected(tester), ArrowBlitzTab.mode);
    await press(tester, 'back');
    expect(selected(tester), ArrowBlitzTab.home);
    await press(tester, 'tab-mode');
    expect(find.byType(ArrowBlitzModes), findsOneWidget);
    await press(tester, 'rapid');
    expect(find.byType(SnackBar), findsOneWidget);
  });
  testWidgets('tabs stay in place and system Back returns to Home',
      (tester) async {
    device(tester);
    await tester.pumpWidget(const MaterialApp(home: ArrowDemo()));
    final dock = tester.getRect(find.byType(ArrowBlitzBottomBar));
    for (final tab in [
      ArrowBlitzTab.profile,
      ArrowBlitzTab.home,
      ArrowBlitzTab.mode,
      ArrowBlitzTab.mode,
      ArrowBlitzTab.profile,
      ArrowBlitzTab.mode
    ]) {
      await press(tester, 'tab-${tab.name}');
      expect(selected(tester), tab);
      expect(tester.getRect(find.byType(ArrowBlitzBottomBar)), dock);
      if (tab == ArrowBlitzTab.profile) {
        expect(find.byType(ArrowBlitzMe), findsOneWidget);
      }
      if (tab == ArrowBlitzTab.mode) {
        expect(find.byType(ArrowBlitzModes), findsOneWidget);
      }
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(selected(tester), ArrowBlitzTab.home);
    expect(control('play'), findsOneWidget);
  });
  testWidgets('Profile updates controlled sound, vibration and night settings',
      (tester) async {
    device(tester);
    await tester.pumpWidget(const MaterialApp(home: ArrowDemo()));
    await press(tester, 'settings');
    expect(selected(tester), ArrowBlitzTab.profile);
    for (final id in ['sound', 'vibration', 'dark-mode']) {
      await press(tester, id);
    }
    final me = tester.widget<ArrowBlitzMe>(find.byType(ArrowBlitzMe));
    expect(me.sound, isFalse);
    expect(me.vibration, isFalse);
    expect(me.darkMode, isTrue);
    await press(tester, 'tutorial');
    expect(find.byType(SnackBar), findsOneWidget);
    await press(tester, 'back');
    expect(tester.widget<ArrowBlitzHome>(find.byType(ArrowBlitzHome)).night,
        isTrue);
  });
  testWidgets('the host retains board gestures and all outside controls',
      (tester) async {
    device(tester);
    final calls = <String>[];
    final board = GestureDetector(
        onTap: () => calls.add('grid'),
        onPanStart: (_) => calls.add('drag'),
        behavior: HitTestBehavior.opaque,
        child: const ColoredBox(color: Colors.white));
    await tester.pumpWidget(MaterialApp(
        home: ArrowBlitzGame(
            grid: board,
            level: 2,
            arrows: 73,
            lives: 3,
            difficulty: 'Hard',
            hints: 3,
            onBack: () => calls.add('back'),
            onSettings: () => calls.add('settings'),
            onDifficulty: () => calls.add('difficulty'),
            onHint: () => calls.add('hint'))));
    expect(find.byWidget(board), findsOneWidget);
    await tester.tap(control('board'));
    await tester.drag(control('board'), const Offset(35, -11));
    for (final id in ['back', 'settings', 'difficulty', 'hint']) {
      await press(tester, id);
    }
    expect(calls, ['grid', 'drag', 'back', 'settings', 'difficulty', 'hint']);
    expect(find.text('73'), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.textContaining('December'), findsNothing);
  });
  testWidgets('a zero hint count may disable the button', (tester) async {
    device(tester);
    await tester.pumpWidget(MaterialApp(
        home: ArrowBlitzGame(
            grid: const SizedBox(),
            level: 9514,
            arrows: 912,
            lives: 1,
            difficulty: 'Expert',
            hints: 0,
            onBack: () {},
            onSettings: () {},
            onDifficulty: () {},
            onHint: null)));
    expect(find.text('0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('each page fits phone and tablet constraints and safe insets',
      (tester) async {
    device(tester);
    for (final size in const [
      Size(320, 568),
      Size(360, 720),
      Size(393, 852),
      Size(768, 1024),
      Size(812, 375)
    ]) {
      tester.view.physicalSize = size;
      for (final page in PageId.values) {
        await tester.pumpWidget(MaterialApp(
            home: MediaQuery(
                data: MediaQueryData(
                    size: size,
                    padding: const EdgeInsets.only(top: 26, bottom: 16)),
                child: ArrowDemo(key: ValueKey(page), initial: page))));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (page == PageId.home) {
          final logo = tester.getRect(control('box-wordmark'));
          final play = tester.getRect(control('play'));
          final bar = tester.getRect(find.byType(ArrowBlitzBottomBar));
          expect(logo.center.dx, closeTo(size.width / 2, .01));
          expect(play.center.dx, closeTo(logo.center.dx, .01));
          expect(play.top, greaterThan(logo.bottom));
          expect(play.bottom, lessThan(bar.top));
          expect(bar.bottom, lessThanOrEqualTo(size.height - 16));
        }
        if (page == PageId.game) {
          final area = tester.getRect(control('board'));
          expect(area.top,
              greaterThan(tester.getRect(control('difficulty')).bottom));
          expect(area.bottom, lessThan(tester.getRect(control('hint')).top));
          expect(area.height, greaterThan(145));
        }
      }
    }
  });
}
