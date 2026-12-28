part of '../arrowblitz_shapes.dart';

/// Supply finite width and height, for example ArrowBlitzGame.grid.
/// The parent owns the controller and the existing game's counters.
class ShapeBoard extends StatefulWidget {
  const ShapeBoard(
      {super.key,
      required this.controller,
      this.onCue,
      this.onBlocked,
      this.onRemoved,
      this.onCleared,
      this.enabled = true,
      this.night = false,
      this.showControls = true});
  final ShapeController controller;
  final ValueChanged<int>? onBlocked, onRemoved;
  final VoidCallback? onCleared;
  final ValueChanged<ShapeCue>? onCue;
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
  ShapeContact? _hit;
  bool _entry = false, _struck = false;
  int _epoch = 0;
  void _tick() {
    final h = _hit;
    if (_struck || h == null || _bad == null) return;
    if (_clock.value * ShapeMotion.blocked(h.steps) >=
        ShapeMotion.approach(h.steps)) {
      _struck = true;
      widget.onCue?.call(ShapeCue.impact);
    }
  }

  void _scheduleEntry() {
    if (model.restored || !widget.enabled ||
        model.remaining != model.level.paths.length) return;
    final ticket = ++_epoch;
    _entry = true;
    _clock.value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || ticket != _epoch) return;
      if (widget.enabled) widget.onCue?.call(ShapeCue.entry);
      if (!mounted || ticket != _epoch) return;
      if (widget.enabled && !MediaQuery.disableAnimationsOf(context)) {
        _clock.duration = const Duration(milliseconds: ShapeMotion.entryMs);
        try {
          await _clock.forward(from: 0).orCancel;
        } on scheduler.TickerCanceled {
          return;
        }
      }
      if (mounted && ticket == _epoch) setState(() => _entry = false);
    });
  }
  late int _round;
  Size _size = Size.zero;
  bool _tapOK = false;
  @override
  void initState() {
    super.initState();
    _clock.addListener(_tick);
    _listen();
    _scheduleEntry();
  }

  void _listen() {
    _round = model.round;
    _lastHint = model.hint;
    model.addListener(_sync);
  }

  void _cancel() {
    _epoch++;
    _clock.stop();
    _entry = false;
    _hit = null;
    _struck = false;
    _out = null;
    _bad = null;
    _tapOK = false;
    _view.value = Matrix4.identity();
  }

  void _sync() {
    if (_round != model.round) {
      _round = model.round;
      _cancel();
      _scheduleEntry();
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
      _scheduleEntry();
    } else if (!widget.enabled && old.enabled) {
      _cancel();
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
        _entry ||
        _clock.isAnimating ||
        _out != null ||
        _bad != null ||
        !_tapOK) return;
    final fit = _Fit(model.level, _size);
    final t = (p - fit.origin) / fit.cell;
    final k = model.ownerAt(t.dx.floor(), t.dy.floor());
    if (k == null) return;
    final hit = model.contact(k);
    final path = model.level.paths[k];
    final p0 = path.last, w = model.level.w;
    final d = p0 - path[path.length - 2];
    final steps = d == 1 ? w - p0 % w : d == -1 ? p0 % w + 1
        : d == w ? model.level.h - p0 ~/ w : p0 ~/ w + 1;
    final ms = hit == null ? ShapeMotion.exitMs(steps + path.length)
        : ShapeMotion.blocked(hit.steps);
    final ticket = ++_epoch;
    _clock.value = 0;
    setState(() {
      _hit = hit;
      _struck = false;
      if (hit == null) {
        _out = k;
      } else {
        _bad = k;
      }
    });
    if (hit == null) widget.onCue?.call(ShapeCue.slide);
    if (!mounted || ticket != _epoch) return;
    if (!MediaQuery.disableAnimationsOf(context)) {
      _clock.duration = Duration(milliseconds: ms);
      try {
        await _clock.forward(from: 0).orCancel;
      } on scheduler.TickerCanceled {
        return;
      }
    } else {
      _clock.value = 1;
    }
    if (!mounted || ticket != _epoch || !widget.enabled) return;
    _tick();
    setState(() {
      _out = null;
      _bad = null;
      _hit = null;
    });
    if (hit != null) {
      if (model.active(k) && model.contact(k)?.owner == hit.owner &&
          model.tryArrow(k) == ShapeMove.blocked) {
        widget.onBlocked?.call(k);
      }
      return;
    }
    final result = model.tryArrow(k);
    if (result == ShapeMove.removed || result == ShapeMove.cleared) {
      widget.onRemoved?.call(k);
      if (result == ShapeMove.cleared && mounted && ticket == _epoch) {
        widget.onCue?.call(ShapeCue.clear);
        widget.onCleared?.call();
      }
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
                painter: _ShapePainter(model, _clock, _out, _bad, widget.night, _entry, _hit),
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
  _ShapePainter(this.model, this.clock, this.out, this.bad, this.night, this.entry, this.hit)
      : super(repaint: clock);
  final ShapeController model;
  final Animation<double> clock;
  final int? out, bad;
  final bool night, entry;
  final ShapeContact? hit;

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    final b = model.level, fit = _Fit(b, size);
    c.save();
    c.clipRect(Offset.zero & size);
    c.translate(fit.origin.dx, fit.origin.dy);
    c.scale(fit.cell);
    final ink = night ? const Color(0xffe5f2ff) : Colors.black;
    final red = night ? const Color(0xffff7584) : const Color(0xffe53850);
    final dots = Paint()..color = night
        ? const Color(0xff36547d) : const Color(0xffbed0e8);
    for (int k = 0; k < b.paths.length; k++) {
      final a = b.paths[k];
      if (!model.active(k)) {
        for (final p in a) {
          c.drawCircle(Offset(p % b.w + .5, p ~/ b.w + .5), .06, dots);
        }
        continue;
      }
      if (k == out || k == bad) continue;
      final hint = model.hint == k;
      final color = hint ? const Color(0xff0079ff)
          : model.isRed(k) ? red : ink;
      final f = entry ? ShapeMotion.reveal(b, a, clock.value) : 1.0;
      if (f > 0) _draw(c, b, a, color, 0, hint, reveal: f);
    }
    if (bad != null && hit != null) {
      final h = hit!;
      final time = clock.value * ShapeMotion.blocked(h.steps);
      final atImpact = time >= ShapeMotion.approach(h.steps);
      _draw(c, b, b.paths[bad!], atImpact || model.isRed(bad!) ? red : ink,
          ShapeMotion.displacement(h, time), false);
    }
    if (out != null) {
      final a = b.paths[out!], step = a.last - a[a.length - 2];
      final p = Offset(a.last % b.w + .5, a.last ~/ b.w + .5);
      final x = p.dx + fit.origin.dx / fit.cell;
      final y = p.dy + fit.origin.dy / fit.cell;
      final edge = step == 1 ? size.width / fit.cell - x : step == -1 ? x
          : step > 0 ? size.height / fit.cell - y : y;
      final t = clock.value;
      _draw(c, b, a, const Color(0xff008aff),
          (edge + a.length) * t * (.36 + .64 * t), false);
    }
    c.restore();
  }

  void _draw(Canvas c, ShapeLevel b, List<int> a, Color color, double travel,
      bool hint, {double reveal = 1.0}) {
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
    if (reveal < 1) {
      final metric = stem.computeMetrics().first;
      brush.color = color;
      c.drawPath(metric.extractPath(0, metric.length * reveal),
          brush..strokeWidth = .237);
      if (reveal > .72) {
        brush.color = color.withAlpha((((reveal - .72) / .28) * 255).round());
        c.drawPath(tip, brush..strokeWidth = .052);
        c.drawPath(tip, brush..style = PaintingStyle.fill);
      }
      return;
    }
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
