/// A Flutter level map. The host game owns navigation, saves and level data.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

part 'src/route.dart';
part 'src/art.dart';
part 'src/controls.dart';

/// Place inside a bounded full-screen body. The map reads one-based levels.
/// A null [totalLevels] means the game supports unlimited future levels.
/// Neither tapping Play nor returning from gameplay changes progress here.
/// Pass a new [currentLevel] after the game's verified win and save.
class SkyLevelMap extends StatefulWidget {
  const SkyLevelMap({
    super.key,
    required this.currentLevel,
    required this.totalLevels,
    required this.onPlay,
    this.onMain,
    this.onDaily,
    this.onMe,
    this.showNavigation = true,
    this.varyScenery = true,
    this.animate = true,
    this.isComplete = false,
  })  : assert(currentLevel >= 1),
        assert(totalLevels == null || totalLevels >= currentLevel),
        assert(!showNavigation || (onDaily != null && onMe != null),
            'Supply Daily and Me callbacks, or use the existing bottom bar.'),
        assert(!isComplete || currentLevel == totalLevels);

  final int currentLevel;
  final int? totalLevels;
  final ValueChanged<int> onPlay;
  final VoidCallback? onMain;
  final VoidCallback? onDaily;
  final VoidCallback? onMe;
  final bool showNavigation;
  final bool varyScenery;
  final bool animate;
  final bool isComplete;

  @override
  State<SkyLevelMap> createState() => _SkyLevelMapState();
}

class _SkyLevelMapState extends State<SkyLevelMap>
    with SingleTickerProviderStateMixin {
  late final AnimationController _advance = AnimationController(
      duration: const Duration(milliseconds: 560), vsync: this, value: 1);
  late int _from = widget.currentLevel;

  @override
  void didUpdateWidget(SkyLevelMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentLevel == widget.currentLevel && widget.animate) return;
    final forward = widget.currentLevel == oldWidget.currentLevel + 1;
    _from = oldWidget.currentLevel;
    if (forward &&
        widget.animate &&
        !(MediaQuery.maybeOf(context)?.disableAnimations ?? false)) {
      _advance.forward(from: 0);
    } else {
      _from = widget.currentLevel;
      _advance.value = 1;
    }
  }

  @override
  void dispose() {
    _advance.dispose();
    super.dispose();
  }

  void _play() {
    if (!_advance.isAnimating) widget.onPlay(widget.currentLevel);
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xffa3daff),
        child: LayoutBuilder(builder: (context, bounds) {
          final width = bounds.maxWidth;
          final height = bounds.maxHeight;
          final footer = widget.showNavigation
              ? (width * _footerHeight / _designWidth)
                  .clamp(56.0, math.max(56.0, height * .108))
                  .toDouble()
              : 0.0;
          final boardBottom = widget.showNavigation ? safe.bottom + footer : 0.0;
          final available = height - safe.top - boardBottom;
          if (width < 1 || available < 1) return const SizedBox.shrink();
          final artWidth = math.min(width, available * .76);
          final boardLeft = (width - artWidth) / 2;
          // Reserve space for a usable Play target before laying out the
          // road. The camera can lose vertical room in split-screen mode.
          final naturalScale = math.min(
              artWidth / _designWidth, available / _trackHeight * 1.10);
          final buttonHeight =
              math.min(available * .23, math.max(48.0, 144 * naturalScale));
          final buttonTop = math.min(
              available - buttonHeight - 3,
              math.max(available * 1527 / _trackHeight - buttonHeight * .5,
                  available * .82));
          final roadHeight =
              math.min(available, math.max(0.0, (buttonTop - 4) / .824));
          final scale =
              math.min(naturalScale, roadHeight / _trackHeight * 1.10);
          final chapter =
              widget.varyScenery ? (widget.currentLevel - 1) ~/ _slots : 0;
          return Stack(fit: StackFit.expand, children: [
            if (artWidth < width)
              ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: const _SkyImage(fit: BoxFit.cover),
              ),
            Positioned(
              top: 0,
              bottom: boardBottom,
              left: boardLeft,
              width: artWidth,
              child: ClipRect(
                child: Stack(fit: StackFit.expand, children: [
                  Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: (available + safe.top) *
                          (_trackHeight + _footerHeight) /
                          _trackHeight,
                      child: const _SkyImage()),
                ]),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              bottom: boardBottom,
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: widget.animate &&
                          !MediaQuery.of(context).disableAnimations
                      ? const Duration(milliseconds: 650)
                      : Duration.zero,
                  color: const <Color>[
                    Color(0x00000000),
                    Color(0x21ffbd70),
                    Color(0x206251d5),
                    Color(0x181cd4c2),
                  ][chapter % 4],
                ),
              ),
            ),
            Positioned(
              top: safe.top,
              left: boardLeft,
              width: artWidth,
              height: available,
              child: AnimatedBuilder(
                animation: _advance,
                builder: (context, child) {
                  final t = Curves.easeInOutCubic.transform(_advance.value);
                  final base = t >= 1 ? widget.currentLevel : _from;
                  final progress = base == widget.currentLevel ? 0.0 : t;
                  final limit = widget.totalLevels;
                  final last = limit == null
                      ? 6.0
                      : (limit - base - progress).clamp(0.0, 6.0).toDouble();
                  return Stack(fit: StackFit.expand, children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: roadHeight,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          key: const ValueKey('sky-road'),
                          painter: _Road(last),
                        ),
                      ),
                    ),
                    for (int i = _slots; i >= 0; --i)
                      if ((i < _slots || progress > 0) &&
                          (limit == null || base + i <= limit))
                        _piece(i - progress, base + i, scale, artWidth,
                            roadHeight),
                    child!,
                  ]);
                },
                child: _playButton(artWidth, buttonTop, buttonHeight),
              ),
            ),
            if (widget.showNavigation)
              Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: boardBottom,
                  child: _Navigation(
                    safe: safe,
                    onMain: widget.onMain,
                    onDaily: widget.onDaily,
                    onMe: widget.onMe,
                  )),
          ]);
        }),
      ),
    );
  }

  Widget _piece(double slot, int level, double scale, double w, double h) {
    final strength = (1.0 - slot.abs()).clamp(0.0, 1.0).toDouble();
    final entering = (6.0 - slot).clamp(0.0, 1.0).toDouble();
    final opacity = slot < 0 ? math.max(0.0, 1.0 + slot * 2.0) : entering;
    final p = _position(slot) + Offset(0, slot < 0 ? -slot * 95 : 0);
    final center = Offset(p.dx * w / _designWidth, p.dy * h / _trackHeight);
    final edge = (170 + strength * 87) * scale;
    final active = level == widget.currentLevel;
    return Positioned(
      key: ValueKey('sky-position-$level'),
      left: center.dx - edge / 2,
      top: center.dy - edge / 2,
      width: edge,
      height: edge,
      child: Opacity(
        opacity: opacity,
        child: _PressTarget(
          key: ValueKey('sky-level-$level'),
          label: active ? 'Play level $level' : 'Level $level, upcoming',
          onTap: active ? _play : null,
          child: CustomPaint(
            painter: _Gem(strength),
            child: Center(
              child: SizedBox(
                height: edge * .61,
                width: edge * .545,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _TextArt(
                    '$level',
                    size: (73 + 35 * strength) * scale,
                    weight: (3.25 + strength * 1.45) * scale,
                    color: Color.lerp(
                        const Color(0xff03509e), Colors.white, strength)!,
                    shadow: Color.lerp(const Color(0xadffffff),
                        const Color(0xaa00288c), strength)!,
                    dy: (1.6 + strength * 1.8) * scale,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _playButton(double w, double buttonTop, double buttonHeight) {
    final width = w * .751;
    final scale = math.min(buttonHeight / 144, width / 580);
    return Positioned(
      left: (w - width) * .5,
      top: buttonTop,
      width: width,
      height: buttonHeight,
      child: _PressTarget(
        key: const ValueKey('sky-play'),
        label: widget.isComplete
            ? 'Replay level ${widget.currentLevel}'
            : 'New Game, level ${widget.currentLevel}',
        onTap: _play,
        child: RepaintBoundary(
            child: CustomPaint(
          painter: const _StartArt(),
          child: Stack(children: [
            Positioned(
              left: width * .334,
              width: width * .48,
              top: buttonHeight * .097,
              height: buttonHeight * .445,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _TextArt(widget.isComplete ? 'Replay' : 'New Game',
                    size: 49.5 * scale,
                    weight: 2.25 * scale,
                    dy: 3.6 * scale,
                    shadow: const Color(0x90002d96)),
              ),
            ),
            Positioned(
              left: width * .34,
              width: width * .462,
              top: buttonHeight * .489,
              height: buttonHeight * .344,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _TextArt('Level ${widget.currentLevel}',
                    size: 40.5 * scale,
                    weight: 2.1 * scale,
                    dy: 2.6 * scale,
                    shadow: const Color(0x99002d96)),
              ),
            ),
          ]),
        )),
      ),
    );
  }
}

class _SkyImage extends StatelessWidget {
  const _SkyImage({this.fit = BoxFit.fill});
  final BoxFit fit;
  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/sky.png',
        package: 'sky_level_map',
        fit: fit,
        excludeFromSemantics: true,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
      );
}
