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
      this.onBlockedAt,
      this.onRemovedAt,
      this.onCleared,
      this.arrowColors,
      this.enabled = true,
      this.night = false,
      this.showControls = true});
  final ShapeController controller;
  final ValueChanged<int>? onBlocked, onRemoved;
  final void Function(int index, Offset globalPosition)? onBlockedAt,
      onRemovedAt;
  final VoidCallback? onCleared;
  final ValueChanged<ShapeCue>? onCue;
  final Map<int, Color>? arrowColors;
  final bool enabled, night, showControls;
  @override
  State<ShapeBoard> createState() => _ShapeBoardState();
}

/// Precomputed resting geometry for every arrow on a [ShapeLevel].
/// Built once per level so animation frames never rebuild 100–250 Bezier paths.
class _ShapeGeometry {
  _ShapeGeometry(this.level) {
    final w = level.w;
    final count = level.paths.length;
    stems = List<Path>.filled(count, Path());
    tips = List<Path>.filled(count, Path());
    stemLengths = List<double>.filled(count, 0);
    for (var k = 0; k < count; k++) {
      final a = level.paths[k];
      if (a.length < 2) continue;
      final step = a.last - a[a.length - 2];
      final dir = Offset(
        step.abs() == 1 ? step.toDouble() : 0,
        (step ~/ w).toDouble(),
      );
      final perp = Offset(-dir.dy, dir.dx);
      Offset point(int p) => Offset(p % w + .5, p ~/ w + .5);
      final head = point(a.last);
      final pts = <Offset>[
        for (int j = 0; j < a.length - 1; j++) point(a[j]),
        head - dir * .175,
      ];
      final stem = _buildRoundedStem(pts);
      final base = head - dir * .243;
      final tip = Path()
        ..addPolygon(
          [head + dir * .355, base + perp * .293, base - perp * .293],
          true,
        );
      stems[k] = stem;
      tips[k] = tip;
      final metrics = stem.computeMetrics().iterator;
      stemLengths[k] = metrics.moveNext() ? metrics.current.length : 0;
    }
  }

  final ShapeLevel level;
  late final List<Path> stems;
  late final List<Path> tips;
  late final List<double> stemLengths;
}

Path _buildRoundedStem(List<Offset> pts) {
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
  return stem;
}

class _ShapeBoardState extends State<ShapeBoard>
    with SingleTickerProviderStateMixin {
  final _view = TransformationController();
  late final _clock = AnimationController(vsync: this);
  final _hiddenNotifier = ValueNotifier<int>(0);
  ShapeController get model => widget.controller;
  late _ShapeGeometry _geo = _ShapeGeometry(model.level);
  int? _out, _bad, _lastHint;
  Offset _lastTapGlobal = Offset.zero;
  ShapeContact? _hit;
  bool _entry = false, _struck = false;
  int _epoch = 0;
  int _hiddenVersion = 0;

  void _bumpHidden() {
    _hiddenVersion++;
    _hiddenNotifier.value = _hiddenVersion;
  }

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
    if (model.restored ||
        !widget.enabled ||
        model.remaining != model.level.paths.length) return;
    final ticket = ++_epoch;
    _entry = true;
    _clock.value = 0;
    _bumpHidden();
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
      if (mounted && ticket == _epoch) {
        setState(() => _entry = false);
        _bumpHidden();
      }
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
    _bumpHidden();
  }

  void _sync() {
    if (_round != model.round) {
      _round = model.round;
      _cancel();
      _scheduleEntry();
    }
    if (model.hint != null && _lastHint != model.hint) _zoom(1, fit: true);
    _lastHint = model.hint;
    _bumpHidden();
  }

  @override
  void didUpdateWidget(ShapeBoard old) {
    super.didUpdateWidget(old);
    if (old.controller != model) {
      old.controller.removeListener(_sync);
      _geo = _ShapeGeometry(model.level);
      _cancel();
      _listen();
      _scheduleEntry();
    } else if (!widget.enabled && old.enabled) {
      _cancel();
    } else if (old.night != widget.night ||
        old.arrowColors != widget.arrowColors) {
      _bumpHidden();
    }
  }

  @override
  void dispose() {
    model.removeListener(_sync);
    _clock.dispose();
    _view.dispose();
    _hiddenNotifier.dispose();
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
      ..translateByDouble(x, y, 0.0, 1.0)
      ..scaleByDouble(z, z, 1.0, 1.0);
  }

  /// Immediately commits an already-exiting arrow so rapid consecutive taps
  /// feel crisp and responsive instead of being ignored.
  bool _commitPendingExit() {
    final exiting = _out;
    if (exiting == null) return false;
    final exitPos = _lastTapGlobal;
    _epoch++;
    _clock.stop();
    _out = null;
    final result = model.tryArrow(exiting);
    if (result == ShapeMove.removed || result == ShapeMove.cleared) {
      widget.onRemoved?.call(exiting);
      widget.onRemovedAt?.call(exiting, exitPos);
      if (result == ShapeMove.cleared && mounted) {
        widget.onCue?.call(ShapeCue.clear);
        widget.onCleared?.call();
        return true;
      }
    }
    _bumpHidden();
    return false;
  }

  Future<void> _tap(Offset p, Offset globalPos) async {
    if (!widget.enabled || !_tapOK) return;
    // Allow snappy chaining of free exits without locking the player out.
    if (_out != null) {
      if (_commitPendingExit()) return;
    }
    if (_entry || _bad != null || _clock.isAnimating) return;

    final fit = _Fit(model.level, _size);
    final t = (p - fit.origin) / fit.cell;
    final k = model.ownerAt(t.dx.floor(), t.dy.floor());
    if (k == null) return;
    final hit = model.contact(k);
    final path = model.level.paths[k];
    if (path.length < 2) return;
    final p0 = path.last, w = model.level.w;
    final d = p0 - path[path.length - 2];
    final steps = d == 1
        ? w - p0 % w
        : d == -1
            ? p0 % w + 1
            : d == w
                ? model.level.h - p0 ~/ w
                : p0 ~/ w + 1;
    final ms = hit == null
        ? ShapeMotion.exitMs(steps + path.length)
        : ShapeMotion.blocked(hit.steps);
    final ticket = ++_epoch;
    _clock.value = 0;
    _lastTapGlobal = globalPos;
    _hit = hit;
    _struck = false;
    if (hit == null) {
      _out = k;
    } else {
      _bad = k;
    }
    _bumpHidden();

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
    _out = null;
    _bad = null;
    _hit = null;
    if (hit != null) {
      if (model.active(k) &&
          model.contact(k)?.owner == hit.owner &&
          model.tryArrow(k) == ShapeMove.blocked) {
        widget.onBlocked?.call(k);
        widget.onBlockedAt?.call(k, globalPos);
      }
      _bumpHidden();
      return;
    }
    final result = model.tryArrow(k);
    if (result == ShapeMove.removed || result == ShapeMove.cleared) {
      widget.onRemoved?.call(k);
      widget.onRemovedAt?.call(k, globalPos);
      if (result == ShapeMove.cleared && mounted && ticket == _epoch) {
        widget.onCue?.call(ShapeCue.clear);
        widget.onCleared?.call();
      }
    }
    _bumpHidden();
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
              onTapUp: (d) => _tap(d.localPosition, d.globalPosition),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Cached static layer: never repaints during slide/return/entry frames.
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: _StaticShapePainter(
                        model: model,
                        geo: _geo,
                        repaint: _hiddenNotifier,
                        getHidden: () => _entry ? -1 : (_out ?? _bad),
                        isEntry: () => _entry,
                        night: widget.night,
                        arrowColors: widget.arrowColors,
                      ),
                      size: _size,
                    ),
                  ),
                  // Lightweight active layer: draws only the moving arrow or entry wave.
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: _ActiveShapePainter(
                        model: model,
                        geo: _geo,
                        clock: _clock,
                        getEntry: () => _entry,
                        getOut: () => _out,
                        getBad: () => _bad,
                        getHit: () => _hit,
                        night: widget.night,
                        arrowColors: widget.arrowColors,
                      ),
                      size: _size,
                    ),
                  ),
                ],
              ),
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

Color _arrowColor({
  required int k,
  required ShapeController model,
  required bool night,
  required Map<int, Color>? arrowColors,
  bool forceRed = false,
}) {
  final ink = night ? const Color(0xffe5f2ff) : Colors.black;
  final red = night ? const Color(0xffff7584) : const Color(0xffe53850);
  if (model.hint == k) return const Color(0xff0079ff);
  if (forceRed || model.isRed(k)) return red;
  return arrowColors?[k] ?? ink;
}

class _StaticShapePainter extends CustomPainter {
  _StaticShapePainter({
    required this.model,
    required this.geo,
    required Listenable repaint,
    required this.getHidden,
    required this.isEntry,
    required this.night,
    required this.arrowColors,
  }) : super(repaint: repaint);

  final ShapeController model;
  final _ShapeGeometry geo;
  final int? Function() getHidden;
  final bool Function() isEntry;
  final bool night;
  final Map<int, Color>? arrowColors;

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    final b = model.level, fit = _Fit(b, size);
    final hideAll = isEntry();
    final hidden = getHidden();
    c.save();
    c.clipRect(Offset.zero & size);
    c.translate(fit.origin.dx, fit.origin.dy);
    c.scale(fit.cell);
    final dots = Paint()
      ..color = night ? const Color(0xff36547d) : const Color(0xffbed0e8);
    final brush = Paint()
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (int k = 0; k < b.paths.length; k++) {
      final a = b.paths[k];
      if (!model.active(k)) {
        for (final p in a) {
          c.drawCircle(Offset(p % b.w + .5, p ~/ b.w + .5), .06, dots);
        }
        continue;
      }
      if (hideAll || k == hidden) continue;
      final hint = model.hint == k;
      final color = _arrowColor(
        k: k,
        model: model,
        night: night,
        arrowColors: arrowColors,
      );
      final stem = geo.stems[k];
      final tip = geo.tips[k];
      if (hint) {
        brush.style = PaintingStyle.stroke;
        brush.color = const Color(0xffffcf32);
        c.drawPath(stem, brush..strokeWidth = .78);
        c.drawPath(tip, brush..strokeWidth = .43);
      }
      brush.style = PaintingStyle.stroke;
      brush.color = color;
      c.drawPath(stem, brush..strokeWidth = .237);
      c.drawPath(tip, brush..strokeWidth = .052);
      brush.style = PaintingStyle.fill;
      c.drawPath(tip, brush);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_StaticShapePainter old) =>
      old.model != model ||
      old.geo != geo ||
      old.night != night ||
      old.arrowColors != arrowColors;
}

class _ActiveShapePainter extends CustomPainter {
  _ActiveShapePainter({
    required this.model,
    required this.geo,
    required this.clock,
    required this.getEntry,
    required this.getOut,
    required this.getBad,
    required this.getHit,
    required this.night,
    required this.arrowColors,
  }) : super(repaint: clock);

  final ShapeController model;
  final _ShapeGeometry geo;
  final Animation<double> clock;
  final bool Function() getEntry;
  final int? Function() getOut, getBad;
  final ShapeContact? Function() getHit;
  final bool night;
  final Map<int, Color>? arrowColors;

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    final entry = getEntry();
    final out = getOut();
    final bad = getBad();
    final hit = getHit();
    if (!entry && out == null && (bad == null || hit == null)) return;

    final b = model.level, fit = _Fit(b, size);
    c.save();
    c.clipRect(Offset.zero & size);
    c.translate(fit.origin.dx, fit.origin.dy);
    c.scale(fit.cell);

    final brush = Paint()
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (entry) {
      for (int k = 0; k < b.paths.length; k++) {
        if (!model.active(k)) continue;
        final a = b.paths[k];
        final f = ShapeMotion.reveal(b, a, clock.value);
        if (f <= 0) continue;
        final color = _arrowColor(
          k: k,
          model: model,
          night: night,
          arrowColors: arrowColors,
        );
        if (f >= 1) {
          brush.style = PaintingStyle.stroke;
          brush.color = color;
          c.drawPath(geo.stems[k], brush..strokeWidth = .237);
          c.drawPath(geo.tips[k], brush..strokeWidth = .052);
          brush.style = PaintingStyle.fill;
          c.drawPath(geo.tips[k], brush);
        } else {
          final len = geo.stemLengths[k];
          final metric = geo.stems[k].computeMetrics().first;
          brush.style = PaintingStyle.stroke;
          brush.color = color;
          c.drawPath(
            metric.extractPath(0, len * f),
            brush..strokeWidth = .237,
          );
          if (f > .72) {
            final tipColor =
                color.withAlpha((((f - .72) / .28) * 255).round());
            brush.color = tipColor;
            c.drawPath(geo.tips[k], brush..strokeWidth = .052);
            brush.style = PaintingStyle.fill;
            c.drawPath(geo.tips[k], brush);
          }
        }
      }
      c.restore();
      return;
    }

    if (bad != null && hit != null) {
      final h = hit;
      final time = clock.value * ShapeMotion.blocked(h.steps);
      final atImpact = time >= ShapeMotion.approach(h.steps);
      final color = _arrowColor(
        k: bad,
        model: model,
        night: night,
        arrowColors: arrowColors,
        forceRed: atImpact,
      );
      _drawMoving(c, b, b.paths[bad], color, ShapeMotion.displacement(h, time));
    }

    if (out != null) {
      final a = b.paths[out], step = a.last - a[a.length - 2];
      final p = Offset(a.last % b.w + .5, a.last ~/ b.w + .5);
      final x = p.dx + fit.origin.dx / fit.cell;
      final y = p.dy + fit.origin.dy / fit.cell;
      final edge = step == 1
          ? size.width / fit.cell - x
          : step == -1
              ? x
              : step > 0
                  ? size.height / fit.cell - y
                  : y;
      final t = clock.value;
      _drawMoving(
        c,
        b,
        a,
        arrowColors?[out] ?? const Color(0xff008aff),
        (edge + a.length) * t * (.36 + .64 * t),
      );
    }

    c.restore();
  }

  void _drawMoving(
    Canvas c,
    ShapeLevel b,
    List<int> a,
    Color color,
    double travel,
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
    final stem = _buildRoundedStem(pts);
    final base = head - dir * .243;
    final tip = Path()
      ..addPolygon(
        [head + dir * .355, base + perp * .293, base - perp * .293],
        true,
      );
    final brush = Paint()
      ..color = color
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    c.drawPath(stem, brush..strokeWidth = .237);
    c.drawPath(tip, brush..strokeWidth = .052);
    c.drawPath(tip, brush..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(_ActiveShapePainter old) =>
      old.model != model ||
      old.geo != geo ||
      old.night != night ||
      old.arrowColors != arrowColors;
}
