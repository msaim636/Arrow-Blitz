part of '../arrowblitz_ui.dart';

class ArrowBlitzModes extends StatelessWidget {
  const ArrowBlitzModes({
    super.key,
    required this.onBack,
    required this.onLevels,
    required this.onRapid,
    required this.rapidBest,
    required this.totalLevels,
    required this.unlockedLevels,
    this.rapidSeconds = 60,
    this.night = false,
  })  : assert(
          totalLevels > 0 &&
              unlockedLevels >= 0 &&
              unlockedLevels <= totalLevels,
        ),
        assert(rapidSeconds > 0);
  final VoidCallback onBack, onLevels, onRapid;
  final int rapidBest, totalLevels, unlockedLevels, rapidSeconds;
  final bool night;
  @override
  Widget build(BuildContext context) => _Page(
        drop: 1.0,
        night: night,
        builder: (h) => Stack(
          children: [
            _middle(.110 * h, 77, const _Head('Modes', 51), width: 258),
            _middle(
              .178 * h,
              28,
              _text(
                'Choose how you want to play',
                18,
                color: night ? _white : const Color(0xff134977),
              ),
            ),
            _middle(.319 * h, 137, _card(false), width: 334),
            _middle(.530 * h, 137, _card(true), width: 334),
          ],
        ),
      );

  Widget _card(bool rapid) {
    final title = rapid ? 'Rapid Fire' : 'Levels';
    final count = unlockedLevels == totalLevels
        ? 'All $totalLevels unlocked'
        : '$unlockedLevels of $totalLevels unlocked';
    final tint = rapid ? const Color(0xff994607) : const Color(0xff075abc);
    return _Tap(
      key: ValueKey(rapid ? 'ab-rapid' : 'ab-levels'),
      label: rapid
          ? 'Rapid Fire $rapidSeconds seconds best $rapidBest'
          : 'Levels Sky Map $count',
      go: rapid ? onRapid : onLevels,
      child: _surface(
        radius: 30,
        border: 2.5,
        lift: 5,
        tint: night ? _Tint.navy : _Tint.ice,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 12,
              top: rapid ? 4 : 5,
              child: _Sprite(rapid ? _Symbol.timer : _Symbol.map, 82),
            ),
            Positioned(
              top: 13,
              bottom: 60,
              left: 108,
              right: 67,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _text(
                  title,
                  30,
                  title: true,
                  color: night ? _white : _ink,
                ),
              ),
            ),
            Positioned(
              top: 21,
              right: 16,
              width: 45,
              height: 45,
              child: _surface(
                radius: 23,
                lift: 3,
                border: 1.2,
                tint: rapid ? _Tint.sun : _Tint.blue,
                child: const Icon(
                  Icons.play_arrow_rounded,
                  size: 33,
                  color: _white,
                ),
              ),
            ),
            Positioned(
              bottom: 13,
              left: 15,
              right: 15,
              height: 34,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color:
                      rapid ? const Color(0xffffedcb) : const Color(0xffd8efff),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: Row(
                    children: [
                      Icon(
                        rapid ? Icons.timer_rounded : Icons.location_on_rounded,
                        size: 17,
                        color: tint,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        flex: 11,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _text(
                            rapid ? '${rapidSeconds}s countdown' : 'Sky Map',
                            14,
                            color: tint,
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Icon(
                        rapid
                            ? Icons.emoji_events_rounded
                            : Icons.lock_open_rounded,
                        size: 16,
                        color: tint,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        flex: rapid ? 7 : 11,
                        child: Align(
                          alignment: Alignment.centerRight,
                          widthFactor: 1,
                          child: _text(
                            rapid ? 'Best $rapidBest' : count,
                            14,
                            color: tint,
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
  }
}
