part of '../arrowblitz_rapid.dart';

/// Give the board finite bounds. If using RapidRound, pass onTap: round.tap.
/// With your existing timer, omit onTap. Use onCleared to count and advance.
class RapidBoard extends StatefulWidget {
  const RapidBoard({
    super.key,
    required this.controller,
    this.onTap,
    this.onBlocked,
    this.onCleared,
    this.enabled = true,
    this.night = false,
  });
  final RapidController controller;
  final RapidMove Function(int id)? onTap;
  final VoidCallback? onBlocked, onCleared;
  final bool enabled, night;
  @override
  State<RapidBoard> createState() => _RapidBoardState();
}

class _RapidBoardState extends State<RapidBoard>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this);
  int? _out, _bad;
  late int _round;
  @override
  void initState() {
    super.initState();
    _attach();
  }

  void _attach() {
    _round = widget.controller.round;
    widget.controller.addListener(_changed);
  }

  void _reset() {
    _clock.stop();
    _out = null;
    _bad = null;
  }

  void _changed() {
    if (_round != widget.controller.round) {
      _reset();
      _round = widget.controller.round;
    }
    setState(() {});
  }

  @override
  void didUpdateWidget(RapidBoard old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      _reset();
      _attach();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _clock.dispose();
    super.dispose();
  }

  Future<void> _hit(Offset pos, Size size) async {
    if (!widget.enabled || size.isEmpty) return;
    final c = widget.controller;
    final fit = _Fit(c.level, size), xy = (pos - fit.origin) / fit.cell;
    final id = c.ownerAt(xy.dx.floor(), xy.dy.floor());
    if (id == null) return;
    final action = widget.onTap ?? c.tryArrow;
    final result = action(id);
    if (!mounted || result == RapidMove.ignored) return;
    if (result == RapidMove.cleared) {
      _reset();
      widget.onCleared?.call();
      return;
    }
    final wrong = result == RapidMove.blocked;
    setState(() {
      _out = wrong ? null : id;
      _bad = wrong ? id : null;
    });
    if (wrong) widget.onBlocked?.call();
    // The next tap can interrupt this purely visual effect.
    _clock.duration = Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context)
          ? 1
          : wrong
          ? 140
          : 165,
    );
    try {
      await _clock.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (mounted) {
      setState(() {
        _out = null;
        _bad = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final s = c.biggest;
      return GestureDetector(
        key: const ValueKey('rapid-grid'),
        behavior: HitTestBehavior.opaque,
        onTapUp: (e) => _hit(e.localPosition, s),
        child: RepaintBoundary(
          child: CustomPaint(
            size: s,
            painter: _RapidPainter(
              widget.controller,
              _clock,
              _out,
              _bad,
              widget.night,
            ),
          ),
        ),
      );
    },
  );
}

class _Fit {
  _Fit(RapidLevel b, Size s) {
    cell = math.min(s.width / (b.w + .9), s.height / (b.h + .9));
    origin = Offset((s.width - cell * b.w) / 2, (s.height - cell * b.h) / 2);
  }
  late final double cell;
  late final Offset origin;
}

class _RapidPainter extends CustomPainter {
  _RapidPainter(this.model, this.clock, this.out, this.bad, this.night)
    : super(repaint: clock);
  final RapidController model;
  final Animation<double> clock;
  final int? out, bad;
  final bool night;
  static const _ink = [
    Color(0xff081b47),
    Color(0xff123164),
    Color(0xff15427e),
    Color(0xff1b5398),
  ];
  static const _tone = [
    Color(0xffd8edff),
    Color(0xffe3f2ff),
    Color(0xffedf7ff),
    Color(0xffeff9ff),
  ];
  static const _darkInk = [
    Color(0xfff6fbff),
    Color(0xffd4ecff),
    Color(0xffbcddff),
    Color(0xff9cd3ff),
  ];
  static const _darkTone = [
    Color(0xff163967),
    Color(0xff16355b),
    Color(0xff112c51),
    Color(0xff112847),
  ];

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    final b = model.level, fit = _Fit(b, size);
    c.save();
    c.clipRect(Offset.zero & size);
    c.translate(fit.origin.dx, fit.origin.dy);
    c.scale(fit.cell);
    final paper = Paint()..isAntiAlias = false;
    final shades = night ? _darkTone : _tone;
    // Merge adjacent cells of the same tone, so no grid seams are drawn.
    for (int y = 0; y < b.h; y++) {
      for (int x = 0; x < b.w;) {
        final value = b.tone(y * b.w + x), start = x;
        do {
          x++;
        } while (x < b.w && b.tone(y * b.w + x) == value);
        if (value != 0) {
          c.drawRect(
            Rect.fromLTWH(
              start.toDouble(),
              y.toDouble(),
              (x - start).toDouble(),
              1,
            ),
            paper..color = shades[value - 1],
          );
        }
      }
    }
    for (int k = 0; k < b.paths.length; k++) {
      if (!model.active(k) || k == out) continue;
      final a = b.paths[k];
      final avg = a.fold<int>(0, (v, p) => v + b.tone(p)) / a.length;
      var color =
          (night ? _darkInk : _ink)[avg < 1.5
              ? 0
              : avg < 2.65
              ? 1
              : avg < 3.6
              ? 2
              : 3];
      if (k == model.hint) {
        color = night ? const Color(0xff0041a0) : const Color(0xff0077f9);
      }
      if (k == bad) {
        color = const Color(0xffec304f);
      }
      _draw(c, b, a, color, 0, k == model.hint);
    }
    if (out != null) {
      final a = b.paths[out!], step = a.last - a[a.length - 2];
      final dist = step.abs() == 1
          ? size.width / fit.cell
          : size.height / fit.cell;
      _draw(
        c,
        b,
        a,
        const Color(0xff008aff),
        (dist + a.length + 1) * clock.value * clock.value,
        false,
      );
    }
    c.restore();
  }

  void _draw(
    Canvas c,
    RapidLevel b,
    List<int> a,
    Color color,
    double travel,
    bool hint,
  ) {
    final step = a.last - a[a.length - 2];
    final dir = Offset(
      step.abs() == 1 ? step.toDouble() : 0,
      (step ~/ b.w).toDouble(),
    );
    final perp = Offset(-dir.dy, dir.dx);
    Offset point(int p) => Offset(p % b.w + .5, p ~/ b.w + .5);
    final last = point(a.last);
    final head = last + dir * travel;
    final pts = <Offset>[];
    if (travel < a.length - 1) {
      final i = travel.floor();
      pts.add(Offset.lerp(point(a[i]), point(a[i + 1]), travel - i)!);
      for (int j = i + 1; j < a.length - 1; j++) {
        pts.add(point(a[j]));
      }
    } else {
      pts.add(last + dir * (travel - a.length + 1));
    }
    pts.add(head - dir * .175);
    final stem = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int j = 1; j < pts.length - 1; j++) {
      final mid = pts[j], u = pts[j - 1] - mid, v = pts[j + 1] - mid;
      final r = math.min(.235, math.min(u.distance, v.distance) * .48);
      if (r <= 0) continue;
      final left = mid + u * (r / u.distance),
          right = mid + v * (r / v.distance);
      stem.lineTo(left.dx, left.dy);
      stem.quadraticBezierTo(mid.dx, mid.dy, right.dx, right.dy);
    }
    stem.lineTo(pts.last.dx, pts.last.dy);
    final base = head - dir * .243;
    final tip = Path()
      ..addPolygon([
        head + dir * .355,
        base + perp * .293,
        base - perp * .293,
      ], true);
    final brush = Paint()
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (hint) {
      brush.color = const Color(0xffffcf32);
      c.drawPath(stem, brush..strokeWidth = .78);
      c.drawPath(tip, brush..strokeWidth = .43);
    }
    brush.color = color;
    c.drawPath(stem, brush..strokeWidth = .237);
    c.drawPath(tip, brush..strokeWidth = .052);
    c.drawPath(tip, brush..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(_RapidPainter old) => true;
}
