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
      this.showControls = true,
      this.queueSafeFollowUp = true});
  final ShapeController controller;
  final ValueChanged<int>? onBlocked, onRemoved;
  final void Function(int index, Offset globalPosition)? onBlockedAt,
      onRemovedAt;
  final VoidCallback? onCleared;
  final ValueChanged<ShapeCue>? onCue;
  final Map<int, Color>? arrowColors;
  final bool enabled, night, showControls, queueSafeFollowUp;
  @override
  State<ShapeBoard> createState() => _ShapeBoardState();
}

/// Static background for shaped campaign boards, shared with the Flame view.
/// Each tone is a single path of horizontal runs in board coordinates.
class ShapeBackdrop {
  ShapeBackdrop(ShapeLevel level) {
    if (level.guide.isEmpty || level.kind == 'Grid') return;
    _tones.addAll(List.generate(4, (_) => Path()));
    for (var y = 0; y < level.h; y++) {
      var x = 0;
      while (x < level.w) {
        final first = x;
        final tone = level.tone(y * level.w + x);
        do {
          x++;
        } while (x < level.w && level.tone(y * level.w + x) == tone);
        if (tone < 1 || tone > 4) continue;
        _tones[tone - 1].addRect(Rect.fromLTRB(
          first.toDouble(), y.toDouble(), x.toDouble(), y + 1.0,
        ));
      }
    }
  }

  static const _day = [
    Color(0xffeaf5ff), Color(0xffdeefff), Color(0xffd0e8ff), Color(0xffc2e0ff),
  ];
  static const _night = [
    Color(0xff102a45), Color(0xff123357), Color(0xff183f68), Color(0xff1b4a76),
  ];
  final List<Path> _tones = [];
  final _paint = Paint()..isAntiAlias = false;

  void draw(Canvas canvas, {required bool night}) {
    final palette = night ? _night : _day;
    for (var i = 0; i < _tones.length; i++) {
      canvas.drawPath(_tones[i], _paint..color = palette[i]);
    }
  }
}

/// Geometry is expressed in board cells. Rotation and zoom only change the
/// canvas transform. This cache is scoped to exactly one controller.
class _Paths {
  _Paths(this.level)
      : _still = List<_Geometry?>.filled(level.paths.length, null);
  final ShapeLevel level;
  final List<_Geometry?> _still;
  late final backdrop = ShapeBackdrop(level);
  _Geometry? at(int k) {
    final cached = _still[k];
    if (cached != null) return cached;
    final a = level.paths[k];
    if (a.length < 2) return null;
    return _still[k] = _Geometry.make(level, a, 0);
  }
}

class _Geometry {
  _Geometry(this.stem, this.tip);
  final Path stem, tip;
  late final metric = stem.computeMetrics().first;

  static _Geometry make(ShapeLevel b, List<int> a, double travel) {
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
    return _Geometry(stem, tip);
  }
}

class _ShapeBoardState extends State<ShapeBoard> with TickerProviderStateMixin {
  final _view = TransformationController();
  late final _clock = AnimationController(vsync: this)..addListener(_tick);
  final _exits = <int, AnimationController>{};
  late _Paths _paths;
  ShapeController get model => widget.controller;
  late int _round;
  int _epoch = 0, _revision = 0, _touches = 0;
  int? _bad, _lastHint, _closing, _queued;
  Offset _queuedGlobal = Offset.zero;
  ShapeContact? _hit;
  bool _entry = false, _struck = false, _tapOK = false;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _listen();
    _scheduleEntry();
  }

  void _listen() {
    _paths = _Paths(model.level);
    _round = model.round;
    _lastHint = model.hint;
    model.addListener(_sync);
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
        model.remaining != model.level.paths.length) {
      return;
    }
    final ticket = ++_epoch;
    _entry = true;
    _clock.value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || ticket != _epoch || !_entry) return;
      widget.onCue?.call(ShapeCue.entry);
      if (!mounted || ticket != _epoch || !_entry) return;
      if (!MediaQuery.disableAnimationsOf(context)) {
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

  void _stopFlights() {
    for (final f in _exits.values) {
      f.dispose();
    }
    _exits.clear();
  }

  void _cancel({bool fit = true}) {
    _epoch++;
    _clock.stop();
    _stopFlights();
    _entry = _struck = _tapOK = false;
    _hit = null;
    _bad = _closing = _queued = null;
    if (fit) _view.value = Matrix4.identity();
  }

  void _sync() {
    if (_round != model.round) {
      _round = model.round;
      _cancel();
      _scheduleEntry();
    }
    if (model.hint != null && _lastHint != model.hint) {
      if (_entry) _skipEntry();
      _zoom(1, fit: true);
    }
    _lastHint = model.hint;
    if (mounted) setState(() => _revision++);
  }

  void _skipEntry() {
    _epoch++;
    _entry = false;
    _clock.stop();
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
      _cancel(fit: false);
    }
  }

  @override
  void dispose() {
    _epoch++;
    model.removeListener(_sync);
    _stopFlights();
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
      ..translateByDouble(x, y, 0.0, 1.0)
      ..scaleByDouble(z, z, 1.0, 1.0);
  }

  // A resolved tap is already disambiguated from a pinch or a drag.
  void _tap(Offset p, Offset globalPos) {
    if (!widget.enabled || !_tapOK || _closing != null || _size.isEmpty) return;
    final fit = _Fit(model.level, _size);
    final t = (p - fit.origin) / fit.cell;
    final k = model.ownerAt(t.dx.floor(), t.dy.floor());
    if (k == null) return;
    final path = model.level.paths[k];
    if (path.length < 2) return;
    if (_entry) {
      final visible =
          ShapeMotion.reveal(model.level, path, _clock.value) >= .72;
      setState(_skipEntry);
      // A hidden arrow may skip the reveal, but cannot cost a surprise life.
      if (!visible && !model.isFree(k)) return;
    }
    if (_queued != null) return;
    if (_bad != null) {
      // Keep a single safe intent across the short collision, never an
      // automatic second penalty. Show its highlight immediately.
      if (widget.queueSafeFollowUp && k != _bad && model.isFree(k)) {
        setState(() {
          _queued = k;
          _queuedGlobal = globalPos;
        });
      }
      return;
    }
    _accept(k, globalPos);
  }

  void _accept(int k, Offset globalPos) {
    if (!widget.enabled || !model.active(k) || _closing != null) return;
    final path = model.level.paths[k];
    if (path.length < 2) return;
    final hit = model.contact(k);
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (hit != null) {
      _bounce(k, hit, reduce, globalPos);
      return;
    }
    final ticket = _epoch;
    widget.onCue?.call(ShapeCue.slide);
    if (!mounted || ticket != _epoch || !model.isFree(k)) return;
    final last = model.remaining == 1;
    if (last) _closing = k;
    if (!reduce) {
      final p0 = path.last, w = model.level.w;
      final d = p0 - path[path.length - 2];
      final steps = d == 1
          ? w - p0 % w
          : d == -1
              ? p0 % w + 1
              : d == w
                  ? model.level.h - p0 ~/ w
                  : p0 ~/ w + 1;
      final flight = AnimationController(
        vsync: this,
        duration:
            Duration(milliseconds: ShapeMotion.exitMs(steps + path.length)),
      );
      setState(() => _exits[k] = flight);
      _animateExit(k, flight, ticket, globalPos);
    }
    // Unlock the next arrow immediately. Only the final removal waits,
    // so hosts watching "cleared" cannot open results over moving tails.
    if (!last) {
      _commit(k, ticket, globalPos);
    } else if (_exits.isEmpty) {
      _closing = null;
      _commit(k, ticket, globalPos);
    } else if (reduce) {
      setState(() {});
    }
  }

  void _commit(int k, int ticket, Offset globalPos) {
    if (!mounted || ticket != _epoch || !widget.enabled || !model.isFree(k)) {
      return;
    }
    final result = model.tryArrow(k);
    if (result != ShapeMove.removed && result != ShapeMove.cleared) return;
    widget.onRemoved?.call(k);
    widget.onRemovedAt?.call(k, globalPos);
    if (result == ShapeMove.cleared && mounted && ticket == _epoch) {
      widget.onCue?.call(ShapeCue.clear);
      if (mounted && ticket == _epoch) widget.onCleared?.call();
    }
  }

  Future<void> _animateExit(
      int k, AnimationController f, int ticket, Offset globalPos) async {
    try {
      await f.forward().orCancel;
    } on scheduler.TickerCanceled {
      return;
    }
    if (!mounted || ticket != _epoch || _exits[k] != f) return;
    setState(() {
      _exits.remove(k);
      f.dispose();
    });
    final last = _closing;
    if (last != null && _exits.isEmpty) {
      _closing = null;
      _commit(last, ticket, globalPos);
    }
  }

  Future<void> _bounce(
      int k, ShapeContact hit, bool reduce, Offset globalPos) async {
    final ticket = _epoch;
    _clock.value = 0;
    setState(() {
      _hit = hit;
      _bad = k;
      _struck = false;
    });
    if (!reduce) {
      _clock.duration = Duration(milliseconds: ShapeMotion.blocked(hit.steps));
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
    if (!mounted || ticket != _epoch) return;
    setState(() {
      _bad = null;
      _hit = null;
    });
    if (model.active(k) &&
        model.contact(k)?.owner == hit.owner &&
        model.tryArrow(k) == ShapeMove.blocked) {
      widget.onBlocked?.call(k);
      widget.onBlockedAt?.call(k, globalPos);
    }
    if (_queued == null || !mounted || ticket != _epoch) return;
    // Let the host render a possible last-heart loss before consuming input.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ticket != _epoch || !widget.enabled) return;
      final next = _queued;
      final nextPos = _queuedGlobal;
      setState(() => _queued = null);
      if (next != null && model.isFree(next)) _accept(next, nextPos);
    });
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
              child: Stack(fit: StackFit.expand, children: [
                RepaintBoundary(
                  child: CustomPaint(
                    key: const ValueKey('shape-still'),
                    painter: _RestPainter(
                      model,
                      _paths,
                      _revision,
                      widget.night,
                      _entry,
                      _bad,
                      _closing,
                      _queued,
                      widget.arrowColors,
                    ),
                  ),
                ),
                if (_entry || _bad != null || _exits.isNotEmpty)
                  IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        key: const ValueKey('shape-motion'),
                        willChange: true,
                        painter: _MovingPainter(
                          model,
                          _paths,
                          _clock,
                          widget.night,
                          _entry,
                          _bad,
                          _hit,
                          Map<int, Animation<double>>.of(_exits),
                          widget.arrowColors,
                        ),
                      ),
                    ),
                  ),
              ]),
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
}

class _Fit {
  _Fit(ShapeLevel b, Size s) {
    cell = b.boardScale *
        math.min(s.width / (b.w + .9), s.height / (b.h + .9));
    origin = Offset((s.width - cell * b.w) / 2, (s.height - cell * b.h) / 2);
  }
  late final double cell;
  late final Offset origin;
}

abstract class _Layer extends CustomPainter {
  _Layer(this.model, this.paths, this.night, this.arrowColors,
      {super.repaint});
  final ShapeController model;
  final _Paths paths;
  final bool night;
  final Map<int, Color>? arrowColors;
  Color get ink => night ? const Color(0xffe5f2ff) : model.level.guide.isEmpty
      ? Colors.black : const Color(0xff0b2048);
  Color get red => night ? const Color(0xffff7584) : const Color(0xffe53850);
  final brush = Paint()
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  Color colorFor(int k, {bool hint = false, bool forceRed = false}) {
    if (hint) return const Color(0xff0079ff);
    if (forceRed || model.isRed(k)) return red;
    return arrowColors?[k] ?? ink;
  }

  void draw(Canvas c, _Geometry shape, Color color,
      {bool hint = false, double reveal = 1.0}) {
    final stem = shape.stem, tip = shape.tip;
    brush.style = PaintingStyle.stroke;
    if (reveal < 1) {
      final metric = shape.metric;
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

  _Fit start(Canvas c, Size size) {
    final fit = _Fit(model.level, size);
    c.save();
    c.clipRect(Offset.zero & size);
    c.translate(fit.origin.dx, fit.origin.dy);
    c.scale(fit.cell);
    return fit;
  }
}

// No clock listener here. A HUD-only rebuild compares immutable values,
// including revision, instead of comparing a mutable model with itself.
class _RestPainter extends _Layer {
  _RestPainter(
      ShapeController model,
      _Paths paths,
      this.revision,
      bool night,
      this.entry,
      this.bad,
      this.closing,
      this.queued,
      Map<int, Color>? arrowColors)
      : super(model, paths, night, arrowColors);
  final int revision;
  final int? bad, closing, queued;
  final bool entry;

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    final b = model.level;
    start(c, size);
    paths.backdrop.draw(c, night: night);
    if (!entry) {
      final dots = Paint()
        ..color = night ? const Color(0xff36547d) : const Color(0xffbed0e8);
      for (var k = 0; k < b.paths.length; k++) {
        if (k == bad || k == closing) continue;
        final a = b.paths[k];
        if (!model.active(k)) {
          for (final p in a) {
            c.drawCircle(Offset(p % b.w + .5, p ~/ b.w + .5), .06, dots);
          }
          continue;
        }
        final shape = paths.at(k);
        if (shape == null) continue;
        final hint = model.hint == k || queued == k;
        draw(c, shape, colorFor(k, hint: hint), hint: hint);
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_RestPainter old) =>
      old.paths != paths ||
      old.revision != revision ||
      old.night != night ||
      old.entry != entry ||
      old.bad != bad ||
      old.closing != closing ||
      old.queued != queued ||
      old.arrowColors != arrowColors;
}

class _MovingPainter extends _Layer {
  _MovingPainter(
      ShapeController model,
      _Paths paths,
      this.clock,
      bool night,
      this.entry,
      this.bad,
      this.hit,
      this.exits,
      Map<int, Color>? arrowColors)
      : super(model, paths, night, arrowColors,
            repaint: Listenable.merge([
              if (entry || bad != null) clock,
              ...exits.values,
            ]));
  final Animation<double> clock;
  final bool entry;
  final int? bad;
  final ShapeContact? hit;
  final Map<int, Animation<double>> exits;

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    final b = model.level, fit = start(c, size);
    if (entry) {
      for (int k = 0; k < b.paths.length; k++) {
        if (!model.active(k)) continue;
        final shape = paths.at(k);
        if (shape == null) continue;
        final f = ShapeMotion.reveal(b, b.paths[k], clock.value);
        if (f > 0) draw(c, shape, colorFor(k), reveal: f);
      }
    }
    if (bad != null && hit != null) {
      final a = b.paths[bad!];
      if (a.length >= 2) {
        final h = hit!;
        final time = clock.value * ShapeMotion.blocked(h.steps);
        final atImpact = time >= ShapeMotion.approach(h.steps);
        final travel = ShapeMotion.displacement(h, time);
        draw(
          c,
          _Geometry.make(b, a, travel),
          colorFor(bad!, forceRed: atImpact),
        );
      }
    }
    for (final e in exits.entries) {
      final a = b.paths[e.key];
      if (a.length < 2) continue;
      final step = a.last - a[a.length - 2];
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
      final t = e.value.value;
      final travel = (edge + a.length) * t * (.36 + .64 * t);
      draw(
        c,
        _Geometry.make(b, a, travel),
        arrowColors?[e.key] ?? const Color(0xff008aff),
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_MovingPainter old) =>
      old.paths != paths ||
      old.night != night ||
      old.entry != entry ||
      old.bad != bad ||
      old.hit != hit ||
      old.clock != clock ||
      old.arrowColors != arrowColors ||
      old.exits.length != exits.length ||
      exits.entries.any((e) => old.exits[e.key] != e.value);
}
