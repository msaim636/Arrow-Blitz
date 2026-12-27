import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:arrowblitz_preview/main.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';

Future<void> loadFonts() async {
  for (final pair in {
    'packages/arrowblitz_ui/SkyTitle':
        'packages/arrowblitz_ui/assets/LilitaOne-Regular.ttf',
    'packages/arrowblitz_ui/SkyBody':
        'packages/arrowblitz_ui/assets/Nunito-Bold.ttf',
    'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final f = FontLoader(pair.key)..addFont(rootBundle.load(pair.value));
    await f.load();
  }
}

void main() {
  testWidgets('render the four screens with real app assets', (tester) async {
    final shadowsWereDisabled = debugDisableShadows;
    debugDisableShadows = false;
    try {
      final view = tester.view;
      view.devicePixelRatio = 2;
      addTearDown(view.resetDevicePixelRatio);
      addTearDown(view.resetPhysicalSize);
      await tester.runAsync(loadFonts);
      final key = GlobalKey();
      final captures = <ui.Image>[];
      for (final page in [PageId.home, PageId.modes, PageId.me, PageId.game]) {
        view.physicalSize = const Size(691, 1536);
        await tester.pumpWidget(MaterialApp(
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
                key: key,
                child: ArrowDemo(key: ValueKey(page), initial: page))));
        await tester.runAsync(() async {
          await precacheArrowBlitz(key.currentContext!);
          if (page == PageId.game) {
            await precacheImage(const AssetImage('assets/board-reference.webp'),
                key.currentContext!);
          }
        });
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (const bool.fromEnvironment('CAPTURE')) {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final frame =
                await boundary.toImage(pixelRatio: view.devicePixelRatio);
            captures.add(frame);
            if (page == PageId.game) {
              final data = await rootBundle.load('assets/board-reference.webp');
              final codec =
                  await ui.instantiateImageCodec(data.buffer.asUint8List());
              final source = (await codec.getNextFrame()).image;
              final original =
                  (await source.toByteData())!.buffer.asUint32List();
              final rendered =
                  (await frame.toByteData())!.buffer.asUint32List();
              int differences = 0;
              for (int y = 282; y < 1242; ++y) {
                for (int x = 46; x < 664; ++x) {
                  final index = y * 691 + x;
                  if (original[index] != rendered[index]) differences++;
                }
              }
              source.dispose();
              codec.dispose();
              expect(differences, 0,
                  reason: 'Preserve the exact uploaded grid');
              debugPrint('Grid: $differences of 593280 pixels differ.');
            }
            final png =
                (await frame.toByteData(format: ui.ImageByteFormat.png))!;
            await Directory('../reference').create(recursive: true);
            final file = page == PageId.me
                ? 'Profile'
                : page.name[0].toUpperCase() + page.name.substring(1);
            await File('../reference/ArrowBlitz-$file.png')
                .writeAsBytes(png.buffer.asUint8List());
          });
        }
      }
      if (captures.length == 4) {
        await tester.runAsync(() async {
          final recording = ui.PictureRecorder();
          final canvas = Canvas(recording);
          canvas.drawColor(const Color(0xffe1f3ff), BlendMode.src);
          for (int i = 0; i < 3; i++) {
            final left = 36.0 + 721 * i;
            final dst = Rect.fromLTWH(left, 36, 691, 1536);
            final r = RRect.fromRectAndRadius(dst, const Radius.circular(31));
            canvas.save();
            canvas.clipRRect(r);
            canvas.drawImage(captures[i], Offset(left, 36), Paint());
            canvas.restore();
          }
          final pic = recording.endRecording();
          final result = await pic.toImage(2205, 1608);
          final png = await result.toByteData(format: ui.ImageByteFormat.png);
          await File('../reference/ArrowBlitz-Navigation.png')
              .writeAsBytes(png!.buffer.asUint8List());
          pic.dispose();
          result.dispose();
          for (final img in captures) {
            img.dispose();
          }
        });
        view.devicePixelRatio = 3;
        view.physicalSize = const Size(1170, 2532);
        await tester.pumpWidget(MaterialApp(
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
                key: key, child: const ArrowDemo(key: ValueKey('homeHD')))));
        await tester.runAsync(() => precacheArrowBlitz(key.currentContext!));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final frame =
              await boundary.toImage(pixelRatio: view.devicePixelRatio);
          final png = await frame.toByteData(format: ui.ImageByteFormat.png);
          await File('../reference/ArrowBlitz-Home-HD.png')
              .writeAsBytes(png!.buffer.asUint8List());
          frame.dispose();
        });
      }
    } finally {
      debugDisableShadows = shadowsWereDisabled;
    }
  });
}
