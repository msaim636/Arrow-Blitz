part of '../arrowblitz_ui.dart';

/// Frame for the existing puzzle. This widget never draws arrows, intercepts
/// touches over the board, advances levels or spends hints.
class ArrowBlitzGame extends StatelessWidget {
  const ArrowBlitzGame({
    super.key,
    required this.grid,
    required this.level,
    required this.arrows,
    this.arrowCount,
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
  final ValueListenable<int>? arrowCount;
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
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 14),
          child: Column(
            children: [
              // Slightly enlarged top HUD for comfortable readability
              SizedBox(
                height: 56,
                width: double.infinity,
                child: _hud(),
              ),
              const SizedBox(height: 10),
              // Expanded white board card matching RapidScreen exact size
              Expanded(
                child: _surface(
                  radius: 23,
                  border: 2.4,
                  lift: 4,
                  override: boardColor,
                  tint: night ? _Tint.navy : _Tint.ice,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Column(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                            child: RepaintBoundary(
                              child: SizedBox.expand(
                                key: const ValueKey('ab-board'),
                                child: grid,
                              ),
                            ),
                          ),
                        ),
                        // Hint + Difficulty controls nested inside the board card
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                          child: SizedBox(
                            height: 46,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: _difficultyChip(),
                                ),
                                _hint(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _hud() => Row(
        children: [
          _round(
            Icons.arrow_back_ios_new_rounded,
            'Back',
            onBack,
            diameter: 44,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: SizedBox(
              height: 46,
              child: _surface(
                radius: 23,
                lift: 3,
                border: 1.8,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _text('Level $level', 20, title: true),
                        const SizedBox(width: 11),
                        Container(
                          width: 1.6,
                          height: 22,
                          color: const Color(0x330861c8),
                        ),
                        const SizedBox(width: 10),
                        if (arrowCount == null)
                          _counter(arrows)
                        else
                          ValueListenableBuilder<int>(
                            valueListenable: arrowCount!,
                            builder: (_, count, child) => _counter(count),
                          ),
                        const SizedBox(width: 11),
                        Container(
                          width: 1.6,
                          height: 22,
                          color: const Color(0x330861c8),
                        ),
                        const SizedBox(width: 10),
                        Semantics(
                          label: '$lives lives out of $maxLives',
                          excludeSemantics: true,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (int i = 0; i < maxLives; ++i)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 1.5),
                                  child: Icon(
                                    Icons.favorite_rounded,
                                    size: 24,
                                    color: i < lives
                                        ? const Color(0xfff02c50)
                                        : const Color(0xffb1cee8),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          _round(
            Icons.settings_rounded,
            'Settings',
            onSettings,
            diameter: 44,
          ),
        ],
      );

  Widget _counter(int count) => Semantics(
    label: '$count arrows',
    excludeSemantics: true,
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      const _Sprite(_Symbol.turn, 21),
      const SizedBox(width: 5),
      _text('$count', 19, title: true),
    ]),
  );

  Widget _difficultyChip() => _Tap(
        key: const ValueKey('ab-difficulty'),
        label: 'Difficulty $difficulty',
        go: onDifficulty,
        child: SizedBox(
          height: 30,
          child: _surface(
            radius: 15,
            lift: 1.5,
            border: 1.4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _text(difficulty, 12.5, title: true),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: _blue,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _hint() {
    final showAd = hints == 0;
    final action = showAd ? (onWatchAdForHint ?? onHint) : onHint;
    return SizedBox(
      width: showAd ? 156 : 144,
      height: 44,
      child: _Tap(
        key: const ValueKey('ab-hint'),
        label: showAd ? 'Watch ad for a hint' : 'Hint, $hints available',
        go: action,
        child: Opacity(
          opacity: (action == null && !showAd) ? .65 : 1.0,
          child: _surface(
            radius: 22,
            tint: _Tint.blue,
            border: 1.7,
            lift: 3.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.lightbulb_rounded,
                    size: 23,
                    color: Color(0xffffda39),
                    shadows: [
                      Shadow(
                        color: Color(0x75013b8f),
                        offset: Offset(0, 1.5),
                        blurRadius: 1.4,
                      ),
                    ],
                  ),
                  const SizedBox(width: 5),
                  _text('Hint', 19, title: true, shaded: true, color: _white),
                  const SizedBox(width: 9),
                  Flexible(
                    child: _tag(
                      showAd
                          ? [
                              const Icon(
                                Icons.play_circle_filled_rounded,
                                size: 15,
                                color: Color(0xffff8a00),
                              ),
                              const SizedBox(width: 2.5),
                              _text('AD', 13, title: true, color: _ink),
                            ]
                          : [_text('$hints', 15, title: true, color: _ink)],
                      fill: showAd ? const Color(0xfffff7d6) : _white,
                      height: 25,
                      pad: showAd ? 7 : 8,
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
