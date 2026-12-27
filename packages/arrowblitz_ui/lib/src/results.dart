part of '../arrowblitz_ui.dart';

const _resultsArt = AssetImage('assets/results.png', package: _package);

/// The host owns the timer, the round and the high score.
/// Supply the score after committing the completed round.
class ArrowBlitzTimesUp extends StatelessWidget {
  const ArrowBlitzTimesUp({
    super.key,
    required this.boardsCleared,
    required this.best,
    required this.onRetry,
    required this.onHome,
    this.night = false,
  }) : assert(boardsCleared >= 0 && best >= 0);

  final int boardsCleared, best;
  final VoidCallback onRetry, onHome;
  final bool night;

  @override
  Widget build(BuildContext context) => _EndView(
        timed: true,
        night: night,
        details:
            _RapidSummary(cleared: boardsCleared, best: best, night: night),
        onRetry: onRetry,
        onHome: onHome,
      );
}

/// The level number is one-based. Use the same maximum life count as the HUD.
class ArrowBlitzOutOfLives extends StatelessWidget {
  const ArrowBlitzOutOfLives({
    super.key,
    required this.level,
    required this.onRetry,
    required this.onHome,
    this.maxLives = 3,
    this.night = false,
  }) : assert(level > 0 && maxLives > 0);

  final int level, maxLives;
  final VoidCallback onRetry, onHome;
  final bool night;

  @override
  Widget build(BuildContext context) => _EndView(
        timed: false,
        night: night,
        details: _LevelSummary(level: level, maxLives: maxLives, night: night),
        onRetry: onRetry,
        onHome: onHome,
      );
}

class _EndView extends StatelessWidget {
  const _EndView(
      {required this.timed,
      required this.night,
      required this.details,
      required this.onRetry,
      required this.onHome});
  final bool timed, night;
  final Widget details;
  final VoidCallback onRetry, onHome;

  @override
  Widget build(BuildContext context) => _World(
        night: night,
        drop: 1.135,
        child: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth > c.maxHeight * 1.22 && c.maxWidth >= 535;
          final width = wide ? 720.0 : 390.0;
          final height = wide ? 312.0 : 584.0;
          final unit = math.min(
              1.40,
              math.min(c.maxWidth / width,
                  math.max(.82, c.maxHeight / (wide ? 343 : 710))));
          final extent = math.max(c.maxHeight, height * unit);
          final gap = (extent - height * unit) * (wide ? .5 : .251);
          final heading = timed
              ? const _Head('Time’s ', 57, gold: 'Up!')
              : const _Head('Out of ', 52, gold: 'Lives');
          final headingGroup = SizedBox(
            width: 370,
            height: 282,
            child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  Positioned(
                      top: -6,
                      width: 244,
                      height: 244,
                      child: _ResultPilot(timed)),
                  Positioned(top: 201, width: 360, height: 82, child: heading),
                ]),
          );
          final actions = SizedBox(
              width: 342,
              height: 290,
              child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    Positioned(
                        top: 0,
                        width: 316,
                        height: 100,
                        child: _surface(
                            radius: 31,
                            border: 2.3,
                            lift: 5.5,
                            tint: night ? _Tint.navy : _Tint.ice,
                            child: details)),
                    Positioned(
                        top: 133,
                        width: 267,
                        height: 69,
                        child: _Tap(
                            key: const ValueKey('ab-result-retry'),
                            label: 'Retry',
                            go: onRetry,
                            child: _surface(
                                radius: 39,
                                lift: 5,
                                border: 2.6,
                                tint: _Tint.blue,
                                child: Center(
                                    child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.refresh_rounded,
                                                  color: Color(0xffffde39),
                                                  size: 41,
                                                  shadows: [
                                                    Shadow(
                                                        color:
                                                            Color(0xffe68900),
                                                        offset: Offset(0, 1.5)),
                                                    Shadow(
                                                        color:
                                                            Color(0x81013780),
                                                        offset: Offset(0, 3),
                                                        blurRadius: 3)
                                                  ]),
                                              const SizedBox(width: 8),
                                              _text('Retry', 34,
                                                  title: true,
                                                  shaded: true,
                                                  color: _white),
                                              const SizedBox(width: 9),
                                            ])))))),
                    Positioned(
                        top: 226,
                        width: 166,
                        height: math.max(54.0, 48.0 / unit),
                        child: _Tap(
                            key: const ValueKey('ab-result-home'),
                            label: 'Home',
                            go: onHome,
                            child: _surface(
                                radius: 35,
                                lift: 4,
                                border: 2.0,
                                tint: night ? _Tint.navy : _Tint.ice,
                                child: Center(
                                    child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const SizedBox.square(
                                                  dimension: 32,
                                                  child: _NavIcon(
                                                      ArrowBlitzTab.home)),
                                              const SizedBox(width: 9),
                                              _text('Home', 24,
                                                  title: true,
                                                  color: night
                                                      ? _white
                                                      : const Color(
                                                          0xff0a53aa)),
                                              const SizedBox(width: 4),
                                            ])))))),
                  ]));
          return SingleChildScrollView(
              child: SizedBox(
                  height: extent,
                  width: c.maxWidth,
                  child: Stack(children: [
                    Positioned(
                        top: gap,
                        left: (c.maxWidth - width * unit) / 2,
                        width: width * unit,
                        height: height * unit,
                        child: FittedBox(
                            child: SizedBox(
                                width: width,
                                height: height,
                                child: wide
                                    ? Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceEvenly,
                                        children: [headingGroup, actions])
                                    : Column(children: [
                                        headingGroup,
                                        const SizedBox(height: 12),
                                        actions
                                      ])))),
                  ])));
        }),
      );
}

/// Original art is supplied in two equal square frames, left and right.
class _ResultPilot extends StatelessWidget {
  const _ResultPilot(this.timed);
  final bool timed;
  @override
  Widget build(BuildContext context) => ClipRect(
      child: OverflowBox(
          minWidth: 0,
          maxWidth: double.infinity,
          alignment: timed ? Alignment.centerLeft : Alignment.centerRight,
          child: const AspectRatio(
              aspectRatio: 2,
              child: Image(
                  image: _resultsArt,
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                  filterQuality: FilterQuality.medium))));
}

class _RapidSummary extends StatelessWidget {
  const _RapidSummary(
      {required this.cleared, required this.best, required this.night});
  final int cleared, best;
  final bool night;
  @override
  Widget build(BuildContext context) {
    Widget score(String label, int value, bool record) {
      return Expanded(
          child: Semantics(
              label: '$label $value',
              excludeSemantics: true,
              child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                            height: 25,
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (record) ...[
                                        const Icon(Icons.emoji_events_rounded,
                                            size: 23,
                                            color: Color(0xffffb208),
                                            shadows: [
                                              Shadow(
                                                  color: Color(0xffdf7806),
                                                  offset: Offset(0, 1))
                                            ]),
                                        const SizedBox(width: 5),
                                      ],
                                      _text(label, 17.5,
                                          color: night
                                              ? const Color(0xffd5eafa)
                                              : const Color(0xff285587)),
                                    ]))),
                        const SizedBox(height: 2),
                        SizedBox(
                            height: 46,
                            child: _text('$value', 41,
                                title: true, color: night ? _white : _ink)),
                      ]))));
    }

    return Row(children: [
      score('Boards Cleared', cleared, false),
      Container(
          width: 2,
          height: 56,
          decoration: BoxDecoration(
              color: night ? const Color(0xff4176ab) : const Color(0xffc7e8ff),
              borderRadius: BorderRadius.circular(2))),
      score('Best', best, true)
    ]);
  }
}

class _LevelSummary extends StatelessWidget {
  const _LevelSummary(
      {required this.level, required this.maxLives, required this.night});
  final int level, maxLives;
  final bool night;
  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Level $level. No lives left.',
      excludeSemantics: true,
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
                height: 40,
                child: _text('Level $level', 34,
                    title: true, color: night ? _white : _ink)),
            const SizedBox(height: 4),
            SizedBox(
                height: 33,
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: maxLives > 8
                        ? _text('0 / $maxLives', 22,
                            color: night ? _white : _ink)
                        : Row(mainAxisSize: MainAxisSize.min, children: [
                            for (int i = 0; i < maxLives; i++)
                              Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 3),
                                  child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Icon(Icons.favorite_rounded,
                                            size: 34,
                                            color: night
                                                ? const Color(0xff517fab)
                                                : const Color(0xff9bbfe0)),
                                        Icon(Icons.favorite_rounded,
                                            size: 27,
                                            color: night
                                                ? const Color(0xff35557b)
                                                : const Color(0xffd6eafa))
                                      ]))
                          ]))),
          ])));
}
