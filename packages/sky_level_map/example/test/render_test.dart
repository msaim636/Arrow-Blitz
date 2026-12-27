// Create real images with the Flutter renderer. Run from this example using
// flutter test --dart-define=WRITE_SKY_PREVIEWS=true test/render_test.dart
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sky_level_map/sky_level_map.dart';

void main() {
  testWidgets(
      'the app bundles SkyNunito and the sky, and renders at 841 by 1870',
      (tester) async {
    final view = tester.view;
    view.devicePixelRatio = 2;
    view.physicalSize = const Size(841, 1870);
    addTearDown(view.resetDevicePixelRatio);
    addTearDown(view.resetPhysicalSize);
    final loader = FontLoader('packages/sky_level_map/SkyNunito')
      ..addFont(
          rootBundle.load('packages/sky_level_map/assets/Nunito-Bold.ttf'));
    await tester.runAsync(() async {
      await loader.load();
    });
    final key = GlobalKey();
    MaterialApp root(int level,
            {int total = 100, EdgeInsets safe = EdgeInsets.zero}) =>
        MaterialApp(
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
                key: key,
                child: MediaQuery(
                  data: MediaQueryData.fromView(view).copyWith(padding: safe),
                  child: SkyLevelMap(
                      currentLevel: level,
                      totalLevels: total,
                      onPlay: (_) {},
                      onDaily: () {},
                      onMe: () {},
                      animate: false),
                )));
    await tester.pumpWidget(root(5));
    await tester.runAsync(() async {
      await precacheImage(
          const AssetImage('assets/sky.png', package: 'sky_level_map'),
          key.currentContext!);
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(RawImage), findsOneWidget);
    expect(tester.widget<RawImage>(find.byType(RawImage)).image?.width, 841);
    const write = bool.fromEnvironment('WRITE_SKY_PREVIEWS');
    if (write) {
      Future<void> save(String name) async {
        final bounds =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final bitmap =
              await bounds.toImage(pixelRatio: view.devicePixelRatio);
          final png =
              (await bitmap.toByteData(format: ui.ImageByteFormat.png))!;
          final target = File('../reference/$name.png');
          await target.parent.create(recursive: true);
          await target.writeAsBytes(png.buffer.asUint8List());
          bitmap.dispose();
        });
      }

      await save('flutter-level-5');
      await tester.pumpWidget(root(98));
      await tester.pumpAndSettle();
      await save('flutter-level-98');
      view.physicalSize = const Size(720, 1560);
      await tester.pumpWidget(root(999,
          total: 2000, safe: const EdgeInsets.only(top: 30, bottom: 18)));
      await tester.pumpAndSettle();
      await save('flutter-level-999');
    }
  });
}
