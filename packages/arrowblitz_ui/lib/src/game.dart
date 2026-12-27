part of '../arrowblitz_ui.dart';

/// Frame for the existing puzzle. This widget never draws arrows, intercepts
/// touches over the board, advances levels or spends hints.
class ArrowBlitzGame extends StatelessWidget {
  const ArrowBlitzGame({
    super.key,
    required this.grid,
    required this.level,
    required this.arrows,
    required this.lives,
    required this.difficulty,
    required this.hints,
    required this.onBack,
    required this.onSettings,
    required this.onDifficulty,
    required this.onHint,
    this.onWatchAdForHint,
    this.maxLives = 3,
    this.night = false,
    this.boardColor = Colors.white,
  })  : assert(level > 0 && lives >= 0 && maxLives >= lives && maxLives > 0),
        assert(arrows >= 0 && hints >= 0);

  final Widget grid;
  final int level, arrows, lives, maxLives, hints;
  final String difficulty;
  final VoidCallback onBack, onSettings, onDifficulty;
  final VoidCallback? onHint, onWatchAdForHint;
  final Color boardColor;
  final bool night;

  @override
  Widget build(BuildContext context) => _World(
        night: night,
        drop: 1.60,
        child: LayoutBuilder(
          builder: (context, c) {
            final unit = math.min(
              1.40,
              math.min(c.maxWidth / 350, math.max(.82, c.maxHeight / 690)),
            );
            final header = math.min(c.maxHeight * .206, 110 * unit);
            final bottom = header;
            return Column(
              children: [
                SizedBox(
                  height: header,
                  width: double.infinity,
                  child: FittedBox(fit: BoxFit.contain, child: _hud()),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10 * unit),
                    child: _surface(
                      radius: 23 * unit,
                      border: 2.4 * unit,
                      lift: 4 * unit,
                      override: boardColor,
                      tint: night ? _Tint.navy : _Tint.ice,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20 * unit),
                        child: Padding(
                          padding: EdgeInsets.all(6 * unit),
                          child: SizedBox.expand(
                            key: const ValueKey('ab-board'),
                            child: grid,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: bottom,
                  child: Center(
                    child: SizedBox(
                      width: 174 * unit,
                      height: 53 * unit,
                      child: FittedBox(fit: BoxFit.contain, child: _hint()),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );

  Widget _hud() => SizedBox(
        width: 350,
        height: 110,
        child: Stack(
          children: [
            Positioned(
              left: 11,
              top: 5,
              child: _round(
                Icons.arrow_back_ios_new_rounded,
                'Back',
                onBack,
                diameter: 40,
              ),
            ),
            Positioned(
              right: 11,
              top: 5,
              child: _round(
                Icons.settings_rounded,
                'Settings',
                onSettings,
                diameter: 40,
              ),
            ),
            Positioned(
              left: 66,
              top: 0,
              right: 66,
              height: 58,
              child: _Head('Level $level', 35),
            ),
            Positioned(
              left: 14,
              top: 63,
              height: 32,
              width: 86,
              child: _surface(
                radius: 18,
                lift: 2,
                border: 1.5,
                child: Semantics(
                  label: '$arrows arrows',
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          const _Sprite(_Symbol.turn, 23),
                          const SizedBox(width: 6),
                          _text('$arrows', 19, title: true),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 109,
              right: 109,
              top: 59,
              height: 40,
              child: Semantics(
                label: '$lives lives out of $maxLives',
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < maxLives; ++i)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Icon(
                                Icons.favorite_rounded,
                                size: 38,
                                color: Colors.white,
                                shadows: [
                                  Shadow(
                                    offset: Offset(0, 2),
                                    color: Color(0x50035caa),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                              Icon(
                                Icons.favorite_rounded,
                                size: 32,
                                color: i < lives
                                    ? const Color(0xfff02c50)
                                    : const Color(0xffb1cee8),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 10,
              top: 55,
              height: 48,
              width: 94,
              child: _Tap(
                key: const ValueKey('ab-difficulty'),
                label: 'Difficulty $difficulty',
                go: onDifficulty,
                child: Center(
                  child: SizedBox(
                    width: 89,
                    height: 32,
                    child: _surface(
                      radius: 18,
                      lift: 2,
                      border: 1.5,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              _text(difficulty, 17, title: true),
                              const SizedBox(width: 3),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: _blue,
                                size: 21,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _hint() {
    final showAd = hints == 0;
    final action = showAd ? (onWatchAdForHint ?? onHint) : onHint;
    return SizedBox(
      width: showAd ? 190 : 174,
      height: 53,
      child: _Tap(
        key: const ValueKey('ab-hint'),
        label: showAd ? 'Watch ad for a hint' : 'Hint, $hints available',
        go: action,
        child: Opacity(
          opacity: (action == null && !showAd) ? .65 : 1.0,
          child: _surface(
            radius: 26,
            tint: _Tint.blue,
            border: 1.9,
            lift: 3.6,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.lightbulb_rounded,
                    size: 30,
                    color: Color(0xffffda39),
                    shadows: [
                      Shadow(
                        color: Color(0x75013b8f),
                        offset: Offset(0, 2),
                        blurRadius: 1.8,
                      ),
                    ],
                  ),
                  const SizedBox(width: 6),
                  _text('Hint', 24, title: true, shaded: true, color: _white),
                  const SizedBox(width: 11),
                  Flexible(
                    child: _tag(
                      showAd
                          ? [
                              const Icon(
                                Icons.play_circle_filled_rounded,
                                size: 18,
                                color: Color(0xffff8a00),
                              ),
                              const SizedBox(width: 3),
                              _text('AD', 15, title: true, color: _ink),
                            ]
                          : [_text('$hints', 18, title: true, color: _ink)],
                      fill: showAd ? const Color(0xfffff7d6) : _white,
                      height: 29,
                      pad: showAd ? 8 : 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
