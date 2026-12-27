part of '../arrowblitz_shapes.dart';

/// Supply finite width and height, for example ArrowBlitzGame.grid.
/// The parent owns the controller and the existing game's counters.
class ShapeBoard extends StatefulWidget {
  const ShapeBoard(
      {super.key,
      required this.controller,
      this.onBlocked,
      this.onRemoved,
      this.onCleared,
      this.enabled = true,
      this.night = false,
      this.showControls = true});
  final ShapeController controller;
  final ValueChanged<int>? onBlocked, onRemoved;
  final VoidCallback? onCleared;
  final bool enabled, night, showControls;
  @override
  State<ShapeBoard> createState() => _ShapeBoardState();
}

class _ShapeBoardState extends State<ShapeBoard>
    with SingleTickerProviderStateMixin {
  final _view = TransformationController();
  late final _clock = AnimationController(vsync: this);
  ShapeController get model => widget.controller;
  int? _out, _bad, _lastHint;
  late int _round;
  Size _size = Size.zero;
  bool _tapOK = false;
  @override
  void initState() {
    super.initState();
    _listen();
  }

  void _listen() {
    _round = model.round;
    _lastHint = model.hint;
    model.addListener(_sync);
  }

  void _cancel() {
    _clock.stop();
    _out = null;
    _bad = null;
    _tapOK = false;
    _view.value = Matrix4.identity();
  }

  void _sync() {
    if (_round != model.round) {
      _round = model.round;
      _cancel();
    }
    if (model.hint != null && _lastHint != model.hint) _zoom(1, fit: true);
    _lastHint = model.hint;
    setState(() {});
  }

  @override
  void didUpdateWidget(ShapeBoard old) {
    super.didUpdateWidget(old);
    if (old.controller != model) {
      old.controller.removeListener(_sync);
      _cancel();
      _listen();
    }
  }

  @override
  void dispose() {
    model.removeListener(_sync);
    _clock.dispose();
    _view.dispose();
    super.dispose();
  }

  void _zoom(double factor, {bool fit = false}) {
    final focus = _size.center(Offset.zero);
    final world = _view.toScene(focus);
    final z =
        fit ? 1.0 : (_view.value.getMaxScaleOnAxis() * factor).clamp(1.0, 5.0);
    final x = (focus.dx - world.dx * z).clamp(_size.width * (1 - z), 0.0);
    final y = (focus.dy - world.dy * z).clamp(_size.height * (1 - z), 0.0);
    _view.value = Matrix4.identity()
      ..translate(x, y)
      ..scale(z);
  }

  Future<void> _tap(Offset p) async {
    if (!widget.enabled ||
        _clock.isAnimating ||
        _out != null ||
        _bad != null ||
        !_tapOK) return;
    final fit = _Fit(model.level, _size);
    final t = (p - fit.origin) / fit.cell;
    final k = model.ownerAt(t.dx.floor(), t.dy.floor());
    if (k == null) return;
    final legal = model.isFree(k);
    setState(() {
      if (legal) {
        _out = k;
      } else {
        _bad = k;
      }
    });
    final reduce = MediaQuery.disableAnimationsOf(context);
    _clock.duration = Duration(
        milliseconds: reduce
            ? 1
            : legal
                ? 310
                : 205);
    try {
      await _clock.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    setState(() {
      _out = null;
      _bad = null;
    });
    if (!widget.enabled) return;
    if (!legal) {
      widget.onBlocked?.call(k);
      return;
    }
    final result = model.tryArrow(k);
    if (result == ShapeMove.removed || result == ShapeMove.cleared) {
      widget.onRemoved?.call(k);
      if (result == ShapeMove.cleared) widget.onCleared?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final area = LayoutBuilder(builder: (context, box) {
      _size = box.biggest;
      return Listener(
          onPointerDown: (d) {
            _tapOK = (_touches++ == 0);
          },
          onPointerUp: (_) {
            _touches = math.max(0, _touches - 1);
          },
          onPointerCancel: (_) {
            _touches = math.max(0, _touches - 1);
            _tapOK = false;
          },
          child: InteractiveViewer(
            transformationController: _view,
            minScale: 1,
            maxScale: 5,
            child: GestureDetector(
              key: const ValueKey('shape-grid'),
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _tap(d.localPosition),
              child: RepaintBoundary(
                  child: CustomPaint(
                painter: _ShapePainter(model, _clock, _out, _bad, widget.night),
                size: _size,
              )),
            ),
          ));
    });
    if (!widget.showControls) return area;
    final color = widget.night ? Colors.white : const Color(0xff165898);
    return Column(children: [
      Expanded(child: area),
      SizedBox(
          height: 44,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(
                tooltip: 'Zoom out',
                onPressed: () => _zoom(1 / 1.5),
                color: color,
                icon: const Icon(Icons.remove_circle_outline_rounded)),
            Flexible(
                child: TextButton(
                    onPressed: () => _zoom(1, fit: true),
                    style: TextButton.styleFrom(foregroundColor: color),
                    child: Text(model.level.name,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: const TextStyle(fontWeight: FontWeight.w800)))),
            IconButton(
                tooltip: 'Fit board',
                onPressed: () => _zoom(1, fit: true),
                color: color,
                icon: const Icon(Icons.fit_screen_rounded)),
            IconButton(
                tooltip: 'Zoom in',
                onPressed: () => _zoom(1.5),
                color: color,
                icon: const Icon(Icons.add_circle_outline_rounded)),
          ])),
    ]);
  }

  int _touches = 0;
}

class _Fit {
  _Fit(ShapeLevel b, Size s) {
    cell = math.min(s.width / (b.w + .9), s.height / (b.h + .9));
    origin = Offset((s.width - cell * b.w) / 2, (s.height - cell * b.h) / 2);
  }
  late final double cell;
  late final Offset origin;
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.model, this.clock, this.out, this.bad, this.night)
      : super(repaint: clock);
  final ShapeController model;
  final Animation<double> clock;
  final int? out, bad;
  final bool night;
  static const _ink = [
    Color(0xff081b47),
    Color(0xff123164),
    Color(0xff15427e),
    Color(0xff1b5398)
  ];
  static const _tone = [
    Color(0xffd8edff),
    Color(0xffe3f2ff),
    Color(0xffedf7ff),
    Color(0xffeff9ff)
  ];
  static const _darkInk = [
    Color(0xfff6fbff),
    Color(0xffd4ecff),
    Color(0xffbcddff),
    Color(0xff9cd3ff)
  ];
  static const _darkTone = [
    Color(0xff163967),
    Color(0xff16355b),
    Color(0xff112c51),
    Color(0xff112847)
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
        if (value != 0)
          c.drawRect(
              Rect.fromLTWH(
                  start.toDouble(), y.toDouble(), (x - start).toDouble(), 1),
              paper..color = shades[value - 1]);
      }
    }
    for (int k = 0; k < b.paths.length; k++) {
      if (!model.active(k) || k == out) continue;
      final a = b.paths[k];
      final avg = a.fold<int>(0, (v, p) => v + b.tone(p)) / a.length;
      var color = (night ? _darkInk : _ink)[avg < 1.5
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
      final dist =
          step.abs() == 1 ? size.width / fit.cell : size.height / fit.cell;
      _draw(c, b, a, const Color(0xff008aff),
          (dist + a.length + 1) * clock.value * clock.value, false);
    }
    c.restore();
  }

  void _draw(Canvas c, ShapeLevel b, List<int> a, Color color, double travel,
      bool hint) {
    final step = a.last - a[a.length - 2];
    final dir =
        Offset(step.abs() == 1 ? step.toDouble() : 0, (step ~/ b.w).toDouble());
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
      ..addPolygon(
          [head + dir * .355, base + perp * .293, base - perp * .293], true);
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
  bool shouldRepaint(_ShapePainter old) => true;
}
