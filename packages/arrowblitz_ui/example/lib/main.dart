// UI-only preview. In the host game, supply its live board, routes and data.
import 'dart:math' as math;
import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';

void main() => runApp(
    const MaterialApp(debugShowCheckedModeBanner: false, home: ArrowDemo()));

enum PageId { home, modes, me, game }

class ArrowDemo extends StatefulWidget {
  const ArrowDemo({super.key, this.initial = PageId.home});
  final PageId initial;
  @override
  State<ArrowDemo> createState() => _ArrowDemoState();
}

class _ArrowDemoState extends State<ArrowDemo> {
  bool sound = true, vibrate = true, night = false;

  void note(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)));

  void showPuzzle() => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const ArrowDemo(initial: PageId.game)));

  void showSettings() => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const ArrowDemo(initial: PageId.me)));

  @override
  Widget build(BuildContext context) {
    if (widget.initial == PageId.game) {
      return Scaffold(
          body: ArrowBlitzGame(
              level: 2,
              arrows: 73,
              lives: 3,
              difficulty: difficulty,
              hints: hints,
              onBack: () => Navigator.maybePop(context),
              onSettings: showSettings,
              onDifficulty: changeDifficulty,
              onHint: hints == 0
                  ? null
                  : () {
                      setState(() => hints--);
                      note('This sample only updates the hint count.');
                    },
              night: night,
              grid: const BoardFixture()));
    }
    final initial = switch (widget.initial) {
      PageId.modes => ArrowBlitzTab.mode,
      PageId.me => ArrowBlitzTab.profile,
      _ => ArrowBlitzTab.home,
    };
    return Scaffold(
        body: ArrowBlitzHome(
      initialTab: initial,
      night: night,
      modesBuilder: (context, goHome) => ArrowBlitzModes(
          onBack: goHome,
          onLevels: showPuzzle,
          onRapid: () => note('Connect the game’s timed round here.'),
          rapidBest: 0,
          totalLevels: 250,
          unlockedLevels: 250,
          night: night),
      profileBuilder: (context, goHome) => ArrowBlitzMe(
          onBack: goHome,
          playerName: 'Player',
          currentLevel: 2,
          totalLevels: 250,
          rapidBest: 0,
          sound: sound,
          vibration: vibrate,
          darkMode: night,
          onSound: (value) => setState(() => sound = value),
          onVibration: (value) => setState(() => vibrate = value),
          onDarkMode: (value) => setState(() => night = value),
          onReplayTutorial: () => note('Connect the game’s tutorial here.')),
    ));
  }

  String difficulty = 'Hard';
  int hints = 3;
  Future<void> changeDifficulty() async {
    final selected = await showDialog<String>(
        context: context,
        builder: (ctx) =>
            SimpleDialog(title: const Text('Difficulty'), children: [
              for (final option in ['Easy', 'Normal', 'Hard'])
                SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, option),
                    child: Text(option))
            ]));
    if (mounted && selected != null) setState(() => difficulty = selected);
  }
}

/// A viewport on the uploaded screenshot, exclusively for visual comparison.
/// No board image is included in the production package's assets.
class BoardFixture extends StatelessWidget {
  const BoardFixture({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        // At the reference viewport this samples one source pixel per display
        // pixel. The original board's center is offset by (9.5, -6) pixels.
        final factor = math.min(MediaQuery.sizeOf(context).width / 691,
            math.min(box.maxWidth / 614, box.maxHeight / 980));
        return Center(
            child: Transform.translate(
                offset: Offset(9.5 * factor, -6 * factor),
                child: SizedBox(
                    width: 618 * factor,
                    height: 960 * factor,
                    child: Stack(clipBehavior: Clip.hardEdge, children: [
                      Positioned(
                          left: -46 * factor,
                          top: -282 * factor,
                          width: 691 * factor,
                          height: 1536 * factor,
                          child: const Image(
                              image: AssetImage('assets/board-reference.webp'),
                              fit: BoxFit.fill,
                              excludeFromSemantics: true,
                              filterQuality: FilterQuality.none)),
                    ]))));
      });
}
