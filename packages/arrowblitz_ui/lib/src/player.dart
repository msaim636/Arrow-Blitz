part of '../arrowblitz_ui.dart';

/// Controlled settings. Bind fields and callbacks to the host's settings store.
class ArrowBlitzMe extends StatelessWidget {
  const ArrowBlitzMe({
    super.key,
    required this.onBack,
    required this.playerName,
    required this.currentLevel,
    required this.totalLevels,
    required this.rapidBest,
    required this.sound,
    required this.vibration,
    required this.darkMode,
    required this.onSound,
    required this.onVibration,
    required this.onDarkMode,
    required this.onReplayTutorial,
    this.avatar,
  });
  final String playerName;
  final int currentLevel, totalLevels, rapidBest;
  final bool sound, vibration, darkMode;
  final ValueChanged<bool> onSound, onVibration, onDarkMode;
  final VoidCallback onBack, onReplayTutorial;
  final Widget? avatar;
  @override
  Widget build(BuildContext context) {
    final shade = darkMode ? _Tint.navy : _Tint.ice;
    final ink = darkMode ? _white : _ink;
    return _Page(
      night: darkMode,
      drop: 1.0,
      builder: (h) {
        final lead = (h - 730) * .20;
        return Stack(
          children: [
            _middle(46, 65, const _Head('Profile', 43), width: 179),
            _middle(
              162 + lead,
              117,
              _surface(
                tint: shade,
                radius: 29,
                lift: 5,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 8,
                      top: -8,
                      width: 105,
                      height: 119,
                      child: Center(
                        child: avatar ?? const _Sprite(_Symbol.pilot, 112),
                      ),
                    ),
                    Positioned(
                      left: 130,
                      top: 11,
                      height: 40,
                      right: 16,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _text(playerName, 29, title: true, color: ink),
                      ),
                    ),
                    Positioned(
                      left: 130,
                      top: 52,
                      height: 23,
                      right: 16,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.flag_rounded,
                            size: 19,
                            color: Color(0xff188aff),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: _text(
                              'Level $currentLevel / $totalLevels',
                              16,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 130,
                      top: 79,
                      height: 23,
                      right: 16,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.emoji_events_rounded,
                            size: 19,
                            color: Color(0xffeda000),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: _text(
                              'Rapid Best  $rapidBest',
                              16,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              width: 337,
            ),
            _middle(
              340 + lead,
              192,
              _surface(
                tint: shade,
                lift: 5,
                radius: 28,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _toggle(
                      context,
                      'Sound',
                      sound
                          ? Icons.volume_down_rounded
                          : Icons.volume_off_rounded,
                      sound,
                      onSound,
                    ),
                    _toggle(
                      context,
                      'Vibration',
                      Icons.smartphone_rounded,
                      vibration,
                      onVibration,
                    ),
                    _toggle(
                      context,
                      'Dark Mode',
                      Icons.nightlight_round,
                      darkMode,
                      onDarkMode,
                    ),
                  ],
                ),
              ),
              width: 337,
            ),
            _middle(
              493 + lead,
              61,
              _Tap(
                key: const ValueKey('ab-tutorial'),
                label: 'Replay Tutorial',
                go: onReplayTutorial,
                child: _surface(
                  tint: _Tint.blue,
                  radius: 25,
                  lift: 4,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.play_circle_fill_rounded,
                        size: 28,
                        color: _white,
                      ),
                      const SizedBox(width: 11),
                      Flexible(
                        child: _text(
                          'Replay Tutorial',
                          23,
                          title: true,
                          color: _white,
                          shaded: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              width: 300,
            ),
          ],
        );
      },
    );
  }

  Widget _toggle(
    BuildContext context,
    String label,
    IconData icon,
    bool value,
    ValueChanged<bool> update,
  ) {
    return SizedBox(
      height: 58,
      child: _Tap(
        key: ValueKey('ab-${label.toLowerCase().replaceAll(' ', '-')}'),
        label: label,
        toggled: value,
        go: () => update(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 21),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 36,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: darkMode
                        ? const Color(0xff3064a1)
                        : const Color(0xffd9eeff),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    icon,
                    size: 23,
                    color: darkMode ? _white : const Color(0xff106dd5),
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _text(label, 19, color: darkMode ? _white : _ink),
                ),
              ),
              AnimatedContainer(
                duration: MediaQuery.of(context).disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                width: 56,
                height: 32,
                padding: const EdgeInsets.all(3),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color:
                      value ? const Color(0xff0878ee) : const Color(0xff9db9d4),
                ),
                child: const SizedBox.square(
                  dimension: 26,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _white,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x40054b81),
                          offset: Offset(0, 1.5),
                          blurRadius: 3,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
