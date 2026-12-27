part of '../arrowblitz_ui.dart';

const _tutorialArt = AssetImage('assets/tutorial.png', package: _package);

/// A self-contained practice board. The host chooses the destination and
/// persists onboarding state. A new instance starts with three arrows.
class ArrowBlitzTutorial extends StatefulWidget {
  const ArrowBlitzTutorial({
    super.key,
    required this.onComplete,
    required this.onSkip,
    this.onProgress,
    this.night = false,
  });

  final VoidCallback onComplete, onSkip;

  /// Called once for each arrow that has left the board, with values 1 to 3.
  final ValueChanged<int>? onProgress;
  final bool night;

  @override
  State<ArrowBlitzTutorial> createState() => _ArrowBlitzTutorialState();
}

class _ArrowBlitzTutorialState extends State<ArrowBlitzTutorial>
    with TickerProviderStateMixin {
  late final AnimationController _exit = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 350));
  late final AnimationController _point = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400));
  Timer? _completion;
  int _cleared = 0;
  bool _moving = false, _closed = false;
  bool? _reduced;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce != _reduced) {
      _reduced = reduce;
      if (reduce) {
        _point.reset();
      } else if (!_moving && !_closed && _cleared < 3) {
        _point.forward(from: 0);
      }
    }
  }

  void _finish(bool complete) {
    if (_closed || !mounted) return;
    _closed = true;
    _completion?.cancel();
    _point.stop();
    _exit.stop();
    if (complete) {
      widget.onComplete();
    } else {
      widget.onSkip();
    }
  }

  Future<void> _clear(int index) async {
    if (_closed || _moving || index != _cleared || index >= 3) return;
    _point.stop();
    if (!_reduced!) {
      setState(() => _moving = true);
      try {
        await _exit.forward(from: 0).orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (!mounted || _closed) return;
    setState(() {
      _moving = false;
      _cleared++;
    });
    if (_cleared == 3) {
      _completion =
          Timer(const Duration(milliseconds: 950), () => _finish(true));
    } else if (!_reduced!) {
      _point.forward(from: 0);
    }
    widget.onProgress?.call(_cleared);
  }

  @override
  void dispose() {
    _completion?.cancel();
    _exit.dispose();
    _point.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _World(
      night: widget.night,
      coverWide: true,
      drop: 1.195,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final wide = w >= 540 && w > h * 1.15;
        final width = wide ? 740.0 : 390.0, height = wide ? 388.0 : 638.0;
        final unit = math.min(
            1.38, math.min(w / width, math.max(.77, h / (wide ? 391 : 741))));
        final space = math.max(h, height * unit);
        final top = (space - height * unit) * (wide ? 0.5 : 0.13);
        final message = widget.night ? _white : const Color(0xff103e72);
        final intro = SizedBox(
            width: 381,
            height: 286,
            child: Stack(
              alignment: Alignment.topCenter,
              clipBehavior: Clip.none,
              children: [
                const Positioned(
                    top: -2, width: 171, height: 171, child: _TutorialSprite()),
                const Positioned(
                    top: 149,
                    width: 365,
                    height: 73,
                    child: _Head('How to ', 52, gold: 'Play')),
                if (_cleared < 3) ...[
                  Positioned(
                      top: 226,
                      width: 340,
                      height: 24,
                      child: _text('Tap where the hand points', 19.3,
                          color: message)),
                  Positioned(
                      top: 251,
                      width: 340,
                      height: 24,
                      child: _text('to slide the arrow out!', 19.3,
                          color: message)),
                ] else
                  Positioned(
                      top: 230,
                      width: 340,
                      height: 32,
                      child: _text('All three arrows are clear!', 19.3,
                          color: message)),
              ],
            ));
        final panel = SizedBox(
            width: 336,
            height: 322,
            child: _surface(
                radius: 34,
                lift: 6,
                border: 2.5,
                tint: widget.night ? _Tint.navy : _Tint.ice,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(33),
                  child: Stack(children: [
                    for (int i = _cleared + 1; i < 3; i++) _arrow(i),
                    if (_cleared < 3) _arrow(_cleared),
                    if (_cleared < 3 && !_moving) _glove(_cleared),
                    if (_cleared == 3) _success(),
                    Positioned(
                        top: 263,
                        height: 42,
                        left: 30,
                        right: 30,
                        child: _StepMeter(_cleared, widget.night)),
                  ]),
                )));
        return Stack(children: [
          Positioned.fill(
              child: SingleChildScrollView(
                  child: SizedBox(
                      height: space,
                      width: w,
                      child: Stack(children: [
                        Positioned(
                            left: (w - width * unit) / 2,
                            top: top,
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
                                            children: [
                                                intro,
                                                Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            top: 51),
                                                    child: panel)
                                              ])
                                        : Column(children: [
                                            intro,
                                            const SizedBox(height: 10),
                                            panel
                                          ]))))
                      ])))),
          if (_cleared < 3)
            Positioned(
                top: wide ? 4 : 14,
                right: math.max(15.0, (w - 515) / 2),
                child: _Tap(
                    key: const ValueKey('ab-tutorial-skip'),
                    label: 'Skip',
                    go: () => _finish(false),
                    child: SizedBox(
                        height: 48,
                        width: 88,
                        child: Center(
                            child: SizedBox(
                                height: 39,
                                width: 84,
                                child: _surface(
                                    radius: 21,
                                    border: 1.6,
                                    lift: 3,
                                    tint: widget.night ? _Tint.navy : _Tint.ice,
                                    child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const SizedBox(width: 6),
                                          Flexible(
                                              child: _text('Skip', 19,
                                                  title: true,
                                                  color: widget.night
                                                      ? _white
                                                      : const Color(
                                                          0xff0c57ac))),
                                          Icon(Icons.chevron_right_rounded,
                                              size: 22,
                                              color:
                                                  widget.night ? _white : _blue)
                                        ]))))))),
        ]);
      }));

  Widget _arrow(int i) {
    final right = i != 1, active = i == _cleared;
    final direction = right ? 'right' : 'left';
    final arrow = SizedBox(
      key: ValueKey('ab-practice-paint-$i'),
      width: 215,
      height: 62,
      child: CustomPaint(painter: _PracticeArrow(right, active)),
    );
    final control =
        SizedBox(width: 225, height: 72, child: Center(child: arrow));
    final moving = active && _moving;
    return Positioned(
        top: 13 + i * 78.0,
        left: right ? 69 : 42,
        child: AnimatedBuilder(
            animation: _exit,
            child: active
                ? _Tap(
                    key: ValueKey('ab-practice-$i'),
                    label: 'Tap the arrow pointing $direction',
                    go: moving ? null : () => _clear(i),
                    child: control)
                : ExcludeSemantics(
                    child: SizedBox(
                        key: ValueKey('ab-practice-$i'), child: control)),
            builder: (context, child) => Transform.translate(
                offset: Offset(
                    moving
                        ? (right ? 285 : -285) *
                            Curves.easeInCubic.transform(_exit.value)
                        : 0,
                    0),
                child: child)));
  }

  Widget _glove(int i) {
    final right = i != 1;
    return Positioned(
        left: right ? 228 : 39,
        top: 38 + 78.0 * i,
        width: 69,
        height: 69,
        child: GestureDetector(
            key: const ValueKey('ab-guiding-hand'),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: () => _clear(i),
            child: AnimatedBuilder(
                animation: _point,
                child: Transform.flip(
                    flipX: !right, child: const _TutorialSprite(glove: true)),
                builder: (context, child) {
                  final tap = (1 - math.cos(_point.value * math.pi * 4)) * .5;
                  return Transform.translate(
                      offset: Offset((right ? 1 : -1) * 2.7 * tap, 6 * tap),
                      child: child);
                })));
  }

  Widget _success() => Positioned(
      top: 36,
      left: 12,
      right: 12,
      height: 181,
      child: Semantics(
          liveRegion: true,
          label: 'Well done!',
          excludeSemantics: true,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox.square(
                dimension: 92,
                child: _surface(
                    tint: _Tint.blue,
                    radius: 46,
                    lift: 5,
                    border: 2.5,
                    child: const Icon(Icons.check_rounded,
                        size: 66, color: Color(0xffffdc41)))),
            const SizedBox(height: 17),
            const SizedBox(
                height: 60, child: _Head('Well ', 42, gold: 'done!')),
          ])));
}

class _TutorialSprite extends StatelessWidget {
  const _TutorialSprite({this.glove = false});
  final bool glove;
  @override
  Widget build(BuildContext context) => ClipRect(
      child: OverflowBox(
          minWidth: 0,
          maxWidth: double.infinity,
          alignment: glove ? Alignment.centerRight : Alignment.centerLeft,
          child: const AspectRatio(
              aspectRatio: 2,
              child: Image(
                  image: _tutorialArt,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true))));
}

class _StepMeter extends StatelessWidget {
  const _StepMeter(this.step, this.night);
  final int step;
  final bool night;
  @override
  Widget build(BuildContext context) => Semantics(
      label: '$step of 3 arrows cleared',
      liveRegion: true,
      excludeSemantics: true,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (int i = 0; i < 3; i++)
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 170),
                  width: 47,
                  height: 11,
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      color: i < step
                          ? const Color(0xff0884f8)
                          : night
                              ? const Color(0xff4d77a4)
                              : const Color(0xffcce6f9)))),
        const SizedBox(width: 10),
        _text('$step / 3', 21,
            title: true, color: night ? _white : const Color(0xff0a539c)),
      ]));
}

/// Draw the tutorial arrows at the device's resolution. The host game's
/// painter and input handlers remain independent of these practice pieces.
class _PracticeArrow extends CustomPainter {
  const _PracticeArrow(this.right, this.active);
  final bool right, active;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 215, size.height / 62);
    if (!right) {
      canvas.translate(215, 0);
      canvas.scale(-1, 1);
    }
    final path = Path()
      ..moveTo(16, 18.5)
      ..lineTo(164, 18.5)
      ..quadraticBezierTo(167, 18.5, 166.6, 15.8)
      ..lineTo(165.4, 10.2)
      ..cubicTo(164, 3.7, 170.3, 2.1, 174.1, 4.3)
      ..lineTo(206.8, 23.4)
      ..cubicTo(212.2, 26.7, 212.2, 30.3, 206.8, 33.6)
      ..lineTo(174.1, 52.8)
      ..cubicTo(169.6, 55.4, 164, 53.1, 165.4, 47.1)
      ..lineTo(166.6, 41.4)
      ..quadraticBezierTo(167, 38.5, 164, 38.5)
      ..lineTo(16, 38.5)
      ..cubicTo(2, 38.5, 2, 18.5, 16, 18.5)
      ..close();
    final edge = active ? const Color(0xff0750be) : const Color(0xff073986);
    final face = active
        ? const [
            Color(0xfffff573),
            Color(0xffffd627),
            Color(0xffffba04),
            Color(0xffff8f00)
          ]
        : const [
            Color(0xff57c8ff),
            Color(0xff319aff),
            Color(0xff136df1),
            Color(0xff104fcf)
          ];
    Paint line(Color color, double size) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = size
      ..color = color;
    canvas.drawShadow(path, const Color(0x820050a6), 4, false);
    final depth = path.shift(const Offset(0, 3.6));
    canvas.drawPath(depth, Paint()..color = edge);
    canvas.drawPath(depth, line(edge, 5.2));
    canvas.drawPath(path, line(edge, 5.2));
    canvas.drawPath(path,
        line(active ? const Color(0xfffffff4) : const Color(0xffdcf6ff), 2.9));
    final gradient = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: face,
            stops: const [0, .38, .61, 1])
        .createShader(const Rect.fromLTWH(0, 4, 214, 50));
    canvas.drawPath(path, Paint()..shader = gradient);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PracticeArrow oldDelegate) =>
      right != oldDelegate.right || active != oldDelegate.active;
}
