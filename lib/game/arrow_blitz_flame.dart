import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' as scheduler;

/// One Flame board for the campaign and generated Rapid rounds. All paths
/// are stored in cell coordinates, independently of zoom or screen size.
class ArrowBlitzFlameGame extends FlameGame {
  ArrowBlitzFlameGame({
    required ShapeController controller,
    this._night = false,
    this._enabled = true,
    this._queueSafeFollowUp = true,
    this._reducedMotion = false,
    this._arrowColors,
    this.onCue,
    this.onBlocked,
    this.onRemoved,
    this.onBlockedAt,
    this.onRemovedAt,
    this.onCleared,
    this.onRequestZoomFit,
    this.autoExitRed = false,
  }) : _controller = controller {
    _bindController(controller);
  }

  // Callbacks to the Flutter host (HUD, audio, persistence, navigation).
  ValueChanged<ShapeCue>? onCue;
  ValueChanged<int>? onBlocked;
  ValueChanged<int>? onRemoved;
  void Function(int index, Offset globalPosition)? onBlockedAt;
  void Function(int index, Offset globalPosition)? onRemovedAt;
  VoidCallback? onCleared;
  VoidCallback? onRequestZoomFit;
  final bool autoExitRed;

  ShapeController _controller;
  late _ArrowPathsCache _paths;
  late int _round;
  int? _lastHint;

  bool _night;
  bool _enabled;
  bool _queueSafeFollowUp;
  bool _reducedMotion;
  bool _hostPaused = false;
  Map<int, Color>? _arrowColors;

  // Board / animation state.
  int _epoch = 0;
  int _revision = 0;
  bool _entry = false;
  double _entryElapsedMs = 0;
  int? _closing;
  Offset _closingGlobal = Offset.zero;
  bool _checkRed = false;
  final List<int> _finished = [];
  int? _queued;
  Offset _queuedGlobal = Offset.zero;
  final Map<int, _ActiveExit> _exits = {};
  _ActiveBounce? _bounce;
  final List<_FloatingPopup> _popups = [];
  final List<_ConfettiParticle> _confetti = [];

  // Cached static layer display-list batches. Re-recording only the single
  // touched batch keeps rapid consecutive taps stall-free with zero full-screen
  // toImage() GPU rasterization or double rendering.
  static const _batchSize = 24;
  final List<ui.Picture?> _batches = [];
  final List<int> _appearance = [];
  int _recordings = 0;
  _BoardFit? _fit;
  bool _staticDirty = true;
  Size _viewportSize = Size.zero;

  // Reusable Paint objects (avoid per-frame allocations).
  final Paint _brush = Paint()
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  final Paint _dotPaint = Paint();
  final Paint _fxPaint = Paint();
  TextPainter? _popupPainter;
  TextPainter get _textPainter => _popupPainter ??= TextPainter(
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
  );

  bool _attachedToWidget = false;

  ShapeController get controller => _controller;
  bool get hasActiveMotion =>
      _checkRed ||
      _entry ||
      _bounce != null ||
      _exits.isNotEmpty ||
      _popups.isNotEmpty ||
      _confetti.isNotEmpty;

  @override
  Color backgroundColor() => Colors.transparent;

  @override
  void onMount() {
    super.onMount();
    _attachedToWidget = true;
    _controller.addListener(_onControllerChanged);
    _round = _controller.round;
    _lastHint = _controller.hint;
    _markStaticDirty();
    _scheduleEntryIfNeeded();
    _syncEngineWake();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    final next = Size(size.x, size.y);
    if (next != _viewportSize) {
      _viewportSize = next;
      _fit = next.isEmpty ? null : _BoardFit(_controller.level, next);
      _markStaticDirty();
    }
  }

  @override
  void onRemove() {
    _attachedToWidget = false;
    _controller.removeListener(_onControllerChanged);
    _cancelMotion(clearFit: false);
    _disposeStaticPicture();
    _popupPainter?.dispose();
    _popupPainter = null;
    super.onRemove();
  }

  void _bindController(ShapeController c) {
    _controller = c;
    _disposeStaticPicture();
    _paths = _ArrowPathsCache(c.level);
    _fit = _viewportSize.isEmpty ? null : _BoardFit(c.level, _viewportSize);
    _round = c.round;
    _lastHint = c.hint;
    if (_attachedToWidget) c.addListener(_onControllerChanged);
    _markStaticDirty();
  }

  /// Swaps the active [ShapeController] in place (used to reuse a single
  /// [ArrowBlitzFlameGame] across Rapid boards or level changes).
  void attachController(
    ShapeController next, {
    Map<int, Color>? arrowColors,
    bool? night,
    bool? enabled,
    bool? queueSafeFollowUp,
    bool? reducedMotion,
  }) {
    final controllerChanged = !identical(_controller, next);
    final colorsChanged = arrowColors != _arrowColors;
    if (night != null && night != _night) {
      _night = night;
      _markStaticDirty();
    }
    if (reducedMotion != null) _reducedMotion = reducedMotion;
    if (queueSafeFollowUp != null) _queueSafeFollowUp = queueSafeFollowUp;
    if (colorsChanged) {
      _arrowColors = arrowColors;
      _markStaticDirty();
    }
    if (controllerChanged) {
      if (_attachedToWidget) _controller.removeListener(_onControllerChanged);
      _cancelMotion(clearFit: true);
      _bindController(next);
      if (enabled != null) _enabled = enabled;
      if (_attachedToWidget) _scheduleEntryIfNeeded();
    } else if (enabled != null && enabled != _enabled) {
      _enabled = enabled;
      if (!_enabled) {
        _cancelMotion(clearFit: false);
      }
    }
    _syncEngineWake();
  }

  void updateConfig({
    required bool night,
    required bool enabled,
    required bool queueSafeFollowUp,
    required bool reducedMotion,
    Map<int, Color>? arrowColors,
  }) {
    var dirty = false;
    if (night != _night) {
      _night = night;
      dirty = true;
    }
    if (arrowColors != _arrowColors) {
      _arrowColors = arrowColors;
      dirty = true;
    }
    _queueSafeFollowUp = queueSafeFollowUp;
    _reducedMotion = reducedMotion;
    if (enabled != _enabled) {
      _enabled = enabled;
      if (!_enabled) {
        _cancelMotion(clearFit: false);
      }
    }
    if (dirty) _markStaticDirty();
    _syncEngineWake();
  }

  void setHostPaused(bool paused) {
    if (_hostPaused == paused) return;
    _hostPaused = paused;
    if (paused) {
      if (_queued != null) {
        _queued = null;
        _markStaticDirty();
      }
      pauseEngine();
    } else {
      _syncEngineWake();
    }
  }

  /// Spawns an in-canvas floating score/penalty popup (e.g. `+10` / `-10` in
  /// Rapid mode) without triggering any Flutter widget rebuilds.
  void spawnPopup(String text, Color color, Offset localOrigin) {
    if (_reducedMotion || !_attachedToWidget) return;
    _popups.add(_FloatingPopup(text: text, color: color, origin: localOrigin));
    _syncEngineWake();
  }

  /// Spawns a lightweight confetti burst inside the Flame canvas on clear.
  void spawnWinBurst() {
    if (_reducedMotion || _viewportSize.isEmpty) return;
    final rng = math.Random(19);
    final w = _viewportSize.width;
    final h = _viewportSize.height;
    const palette = [
      Color(0xFFFDE047),
      Color(0xFF4ADE80),
      Color(0xFFF472B6),
      Color(0xFF38BDF8),
      Color(0xFFFFFFFF),
    ];
    for (var i = 0; i < 28; i++) {
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * math.pi * 0.9;
      final speed = 180.0 + rng.nextDouble() * 240.0;
      _confetti.add(
        _ConfettiParticle(
          x: w * 0.5 + (rng.nextDouble() - 0.5) * w * 0.45,
          y: h * 0.45,
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed - 40,
          rotation: rng.nextDouble() * math.pi,
          vr: (rng.nextDouble() - 0.5) * 8.0,
          color: palette[i % palette.length],
          life: 0.9 + rng.nextDouble() * 0.45,
        ),
      );
    }
    _syncEngineWake();
  }

  void _disposeStaticPicture() {
    for (final picture in _batches) {
      picture?.dispose();
    }
    _batches.clear();
    _appearance.clear();
  }

  void _markStaticDirty() {
    _staticDirty = true;
    _revision++;
    // Hints, theme changes and reduced-motion moves also need a paint when
    // the game loop is sleeping.
    if (isAttached) renderBox.markNeedsPaint();
  }

  void _syncEngineWake() {
    if (!_attachedToWidget) return;
    if (_hostPaused || !hasActiveMotion) {
      if (!paused) pauseEngine();
    } else {
      if (paused) {
        resumeEngine();
        if (isAttached) renderBox.markNeedsPaint();
      }
    }
  }

  void _cancelMotion({required bool clearFit}) {
    _epoch++;
    _entry = false;
    _entryElapsedMs = 0;
    _exits.clear();
    _checkRed = false;
    _finished.clear();
    _bounce = null;
    _closing = null;
    _queued = null;
    _popups.clear();
    _confetti.clear();
    _markStaticDirty();
    if (clearFit) onRequestZoomFit?.call();
    _syncEngineWake();
  }

  void _scheduleEntryIfNeeded() {
    if (_controller.restored ||
        !_enabled ||
        _controller.remaining != _controller.level.paths.length) {
      return;
    }
    if (_reducedMotion) {
      _entry = false;
      _markStaticDirty();
      return;
    }
    final ticket = ++_epoch;
    _entry = true;
    _entryElapsedMs = 0;
    _markStaticDirty();
    _syncEngineWake();
    scheduler.SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_attachedToWidget || ticket != _epoch || !_entry) return;
      onCue?.call(ShapeCue.entry);
    });
  }

  void _skipEntry() {
    _epoch++;
    _entry = false;
    _entryElapsedMs = 0;
    _markStaticDirty();
  }

  void _onControllerChanged() {
    if (_round != _controller.round) {
      _round = _controller.round;
      _lastHint = _controller.hint;
      _cancelMotion(clearFit: true);
      _scheduleEntryIfNeeded();
      return;
    }
    if (_controller.hint != null && _lastHint != _controller.hint) {
      if (_entry) _skipEntry();
      onRequestZoomFit?.call();
    }
    _lastHint = _controller.hint;
    _markStaticDirty();
    _syncEngineWake();
  }

  /// Resolves a confirmed board tap (already disambiguated from pinch/drag).
  void handleBoardTap(Offset localPosition, Offset globalPosition) {
    if (!_attachedToWidget ||
        !_enabled ||
        _hostPaused ||
        _closing != null ||
        _fit == null) {
      return;
    }
    final fit = _fit!;
    final boardCoord = (localPosition - fit.origin) / fit.cell;
    final k = _controller.ownerAt(boardCoord.dx.floor(), boardCoord.dy.floor());
    if (k == null) return;
    final path = _controller.level.paths[k];
    if (path.length < 2) return;

    if (_entry) {
      final t = (_entryElapsedMs / ShapeMotion.entryMs).clamp(0.0, 1.0);
      final visible = ShapeMotion.reveal(_controller.level, path, t) >= 0.72;
      _skipEntry();
      // A hidden arrow may skip the reveal, but must never cost a surprise life.
      if (!visible && !_controller.isFree(k)) {
        _syncEngineWake();
        return;
      }
    }

    if (_queued != null) return;

    if (_bounce != null) {
      // Remember at most one distinct safe follow-up during the bounce.
      if (_queueSafeFollowUp &&
          k != _bounce!.arrowIndex &&
          _controller.isFree(k)) {
        _queued = k;
        _queuedGlobal = globalPosition;
        _markStaticDirty();
      }
      return;
    }

    _acceptArrow(k, globalPosition);
  }

  void _acceptArrow(int k, Offset globalPosition) {
    if (!_enabled ||
        _hostPaused ||
        !_controller.active(k) ||
        _closing != null) {
      return;
    }
    final path = _controller.level.paths[k];
    if (path.length < 2) return;

    final hit = _controller.contact(k);
    if (hit != null) {
      _startBounce(k, hit, globalPosition);
      return;
    }

    final ticket = _epoch;
    onCue?.call(ShapeCue.slide);
    if (!_attachedToWidget || ticket != _epoch || !_controller.isFree(k)) {
      return;
    }

    final isLast = _controller.remaining == 1;
    if (isLast) {
      _closing = k;
      _closingGlobal = globalPosition;
    }

    if (!_reducedMotion) {
      final geo = _paths.at(k);
      final fit = _fit;
      if (geo != null && fit != null) {
        // Compute duration from actual viewport travel distance so short and
        // long arrows glide at the exact same constant speed on 60/90/120Hz.
        final totalCells = fit.exitDistance(geo) + geo.length + 0.45;
        final totalPx = totalCells * fit.cell;
        const exitSpeedPxPerSec = 1080.0;
        final durationMs =
            (totalPx / exitSpeedPxPerSec * 1000.0).clamp(110.0, 580.0);
        // Immediate launch impulse on the first tick after waking from idle.
        _exits[k] = _ActiveExit(totalCells, durationMs)
          ..elapsedMs = paused ? 11.0 : 0.0;
      }
    }

    // Unlock the next arrow immediately for non-final moves. Only the final
    // arrow stays pending until the last visible exit completes.
    if (!isLast) {
      _commitExit(k, ticket, globalPosition);
      _syncEngineWake();
    } else if (_exits.isEmpty) {
      _closing = null;
      _commitExit(k, ticket, globalPosition);
    } else {
      _markStaticDirty();
      _syncEngineWake();
    }
  }

  // Avoid calling _markStaticDirty() twice for the same tap when tryArrow()
  // fires synchronously inside _commitExit().
  void _commitExit(int k, int ticket, Offset globalPosition) {
    if (!_attachedToWidget ||
        ticket != _epoch ||
        !_enabled ||
        !_controller.isFree(k)) {
      return;
    }
    final result = _controller.tryArrow(k);
    if (result != ShapeMove.removed && result != ShapeMove.cleared) return;
    if (autoExitRed && result != ShapeMove.cleared) {
      _checkRed = _controller.hasRed;
      _syncEngineWake();
    }
    onRemoved?.call(k);
    onRemovedAt?.call(k, globalPosition);
    if (result == ShapeMove.cleared && _attachedToWidget && ticket == _epoch) {
      spawnWinBurst();
      onCue?.call(ShapeCue.clear);
      if (_attachedToWidget && ticket == _epoch) onCleared?.call();
    }
  }

  void _startBounce(int k, ShapeContact hit, Offset globalPosition) {
    final ticket = _epoch;
    if (_reducedMotion) {
      onCue?.call(ShapeCue.impact);
      _finishBounce(k, hit, ticket, globalPosition);
      return;
    }
    _bounce = _ActiveBounce(
      arrowIndex: k,
      hit: hit,
      durationMs: ShapeMotion.blocked(hit.steps).toDouble(),
      approachMs: ShapeMotion.approach(hit.steps).toDouble(),
      ticket: ticket,
      globalPos: globalPosition,
    );
    _markStaticDirty();
    _syncEngineWake();
  }

  void _finishBounce(int k, ShapeContact hit, int ticket, Offset globalPos) {
    _bounce = null;
    _markStaticDirty();
    if (!_attachedToWidget || ticket != _epoch || !_enabled) return;

    if (_controller.active(k) &&
        _controller.contact(k)?.owner == hit.owner &&
        _controller.tryArrow(k) == ShapeMove.blocked) {
      onBlocked?.call(k);
      onBlockedAt?.call(k, globalPos);
    }

    final next = _queued;
    if (next == null || !_attachedToWidget || ticket != _epoch) {
      _syncEngineWake();
      return;
    }
    final nextPos = _queuedGlobal;
    // Wait one frame so the host can disable the board on the final heart.
    scheduler.SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_attachedToWidget || ticket != _epoch) return;
      if (!_enabled || _hostPaused) {
        _queued = null;
        _markStaticDirty();
        _syncEngineWake();
        return;
      }
      final candidate = _queued;
      _queued = null;
      _markStaticDirty();
      if (candidate != null && _controller.isFree(candidate)) {
        _acceptArrow(candidate, nextPos);
      } else {
        _syncEngineWake();
      }
    });
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_hostPaused || dt <= 0) return;
    final stepMs = dt.clamp(0.0, 0.05) * 1000.0;
    final stepSec = stepMs / 1000.0;

    // 1. Entry wave.
    if (_entry) {
      _entryElapsedMs += stepMs;
      if (_entryElapsedMs >= ShapeMotion.entryMs) {
        _entry = false;
        _entryElapsedMs = 0;
        _markStaticDirty();
      }
    }

    // 2. Blocked-arrow bounce & return.
    final bounce = _bounce;
    if (bounce != null) {
      bounce.elapsedMs += stepMs;
      if (!bounce.struck && bounce.elapsedMs >= bounce.approachMs) {
        bounce.struck = true;
        onCue?.call(ShapeCue.impact);
      }
      if (bounce.elapsedMs >= bounce.durationMs) {
        _finishBounce(
          bounce.arrowIndex,
          bounce.hit,
          bounce.ticket,
          bounce.globalPos,
        );
      }
    }

    // A shorter final path may finish before a longer, earlier path.
    // Retain the coordinates of the actual closing tap in that case.
    if (_exits.isNotEmpty) {
      _finished.clear();
      for (final entry in _exits.entries) {
        final exit = entry.value;
        exit.elapsedMs += stepMs;
        if (exit.elapsedMs >= exit.durationMs) _finished.add(entry.key);
      }
      for (final k in _finished) {
        _exits.remove(k);
      }
      final closing = _closing;
      if (closing != null && _exits.isEmpty) {
        _closing = null;
        _commitExit(closing, _epoch, _closingGlobal);
      }
    }

    // Check for any freed red arrows as soon as active exits settle.
    if (_checkRed &&
        _exits.isEmpty &&
        _bounce == null &&
        _queued == null &&
        !_entry &&
        _enabled &&
        _closing == null &&
        isAttached) {
      _checkRed = false;
      final k = _controller.firstFreeRed;
      final fit = _fit;
      if (k != null && fit != null) {
        final head = _paths.at(k)!.head;
        _acceptArrow(k, renderBox.localToGlobal(fit.origin + head * fit.cell));
      }
    }

    // Safety net: if a red arrow became unblocked while another animation was
    // finishing, re-arm _checkRed so it auto-exits right away.
    if (autoExitRed &&
        !_checkRed &&
        _exits.isEmpty &&
        _bounce == null &&
        _closing == null &&
        _controller.hasRed &&
        _controller.firstFreeRed != null) {
      _checkRed = true;
    }

    // 4. Floating score popups (Rapid +10 / -10).
    if (_popups.isNotEmpty) {
      for (var i = _popups.length - 1; i >= 0; i--) {
        final p = _popups[i];
        p.elapsedSec += stepSec;
        if (p.elapsedSec >= _FloatingPopup.durationSec) {
          _popups.removeAt(i);
        }
      }
    }

    // 5. Win confetti burst.
    if (_confetti.isNotEmpty) {
      for (var i = _confetti.length - 1; i >= 0; i--) {
        final c = _confetti[i];
        c.elapsed += stepSec;
        if (c.elapsed >= c.life) {
          _confetti.removeAt(i);
          continue;
        }
        c.x += c.vx * stepSec;
        c.y += c.vy * stepSec;
        c.vy += 420.0 * stepSec;
        c.rotation += c.vr * stepSec;
      }
    }

    // Put Flame loop back to sleep as soon as all animations settle.
    if (!hasActiveMotion) {
      pauseEngine();
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final sz = _viewportSize;
    if (sz.isEmpty) return;

    final fit = _fit!;
    canvas.save();
    canvas.clipRect(Offset.zero & sz);
    if (_entry) {
      canvas.translate(fit.origin.dx, fit.origin.dy);
      canvas.scale(fit.cell);
      _paths.backdrop.draw(canvas, night: _night);
      _renderEntry(canvas);
    } else {
      if (_staticDirty) _refreshBatches();
      canvas.translate(fit.origin.dx, fit.origin.dy);
      canvas.scale(fit.cell);
      _paths.backdrop.draw(canvas, night: _night);
      for (final batch in _batches) {
        if (batch != null) canvas.drawPicture(batch);
      }
    }
    if (_bounce != null || _exits.isNotEmpty) _renderMoving(canvas, fit);
    canvas.restore();
    if (_popups.isNotEmpty) _renderPopups(canvas);
    if (_confetti.isNotEmpty) _renderConfetti(canvas);
  }

  // Nonnegative values are ARGB. Negative values describe special states.
  static const _hidden = -1, _dayDot = -2, _nightDot = -3, _highlight = -4;
  int _style(int k) {
    if (k == _bounce?.arrowIndex || k == _closing) return _hidden;
    if (!_controller.active(k)) return _night ? _nightDot : _dayDot;
    if (_controller.hint == k || _queued == k) return _highlight;
    return _colorFor(k).toARGB32();
  }

  // Only scan appearance on a state change. Re-record the affected pieces
  // and reuse the other pictures across taps and animation frames.
  void _refreshBatches() {
    final count = _controller.level.paths.length;
    if (_appearance.length != count) {
      _appearance
        ..clear()
        ..addAll(List<int>.filled(count, _hidden));
    }
    for (var start = 0; start < count; start += _batchSize) {
      final end = math.min(start + _batchSize, count);
      final i = start ~/ _batchSize;
      if (i == _batches.length) _batches.add(null);
      var changed = _batches[i] == null;
      for (var k = start; k < end; k++) {
        final style = _style(k);
        if (_appearance[k] != style) {
          _appearance[k] = style;
          changed = true;
        }
      }
      if (!changed) continue;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      _dotPaint.color = _night
          ? const Color(0xff36547d)
          : const Color(0xffbed0e8);
      for (var k = start; k < end; k++) {
        final style = _appearance[k];
        if (style == _hidden) continue;
        final geo = _paths.at(k);
        if (geo == null) continue;
        if (style == _dayDot || style == _nightDot) {
          for (final center in geo.centers) {
            canvas.drawCircle(center, .06, _dotPaint);
          }
        } else {
          final hint = style == _highlight;
          _drawArrow(canvas, geo, _colorFor(k, hint: hint), hint: hint);
        }
      }
      _batches[i]?.dispose();
      _batches[i] = recorder.endRecording();
      _recordings++;
    }
    _staticDirty = false;
  }

  void _renderEntry(Canvas canvas) {
    final b = _controller.level;
    final t = (_entryElapsedMs / ShapeMotion.entryMs).clamp(0.0, 1.0);
    for (var k = 0; k < b.paths.length; k++) {
      if (!_controller.active(k)) continue;
      final f = ShapeMotion.reveal(b, b.paths[k], t);
      if (f <= 0) continue;
      final geo = _paths.at(k);
      if (geo != null) _drawArrow(canvas, geo, _colorFor(k), reveal: f);
    }
  }

  void _renderMoving(Canvas canvas, _BoardFit fit) {
    final bounce = _bounce;
    if (bounce != null) {
      final k = bounce.arrowIndex;
      _drawMovingArrow(
        canvas,
        _paths.at(k)!,
        ShapeMotion.displacement(bounce.hit, bounce.elapsedMs),
        _colorFor(k, forceRed: bounce.struck),
      );
    }

    for (final entry in _exits.entries) {
      final k = entry.key;
      final exit = entry.value;
      final geo = _paths.at(k)!;
      final t = (exit.elapsedMs / exit.durationMs).clamp(0.0, 1.0);
      // Continuous constant velocity along the original path (and curves).
      final travel = exit.totalCells * t;
      _drawMovingArrow(
        canvas,
        geo,
        travel,
        _arrowColors?[k] ?? const Color(0xff008aff),
      );
    }
  }

  void _drawMovingArrow(Canvas c, _ArrowGeo geo, double travel, Color color) {
    _brush
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = .237;
    final shift = geo.dir * travel;
    final end = geo.stemEnd + shift;
    if (geo.straight || travel >= geo.length) {
      c.drawLine(end - geo.dir * geo.length, end, _brush);
    } else {
      // Trim by arc length. Corners stay in place as the tail travels.
      final path = geo.metric.extractPath(travel, geo.length)
        ..lineTo(end.dx, end.dy);
      c.drawPath(path, _brush);
    }
    c.save();
    c.translate(shift.dx, shift.dy);
    c.drawPath(geo.tip, _brush..strokeWidth = .052);
    c.drawPath(geo.tip, _brush..style = PaintingStyle.fill);
    c.restore();
  }

  void _renderPopups(Canvas canvas) {
    for (final p in _popups) {
      final t = Curves.easeOut.transform(
        (p.elapsedSec / _FloatingPopup.durationSec).clamp(0.0, 1.0),
      );
      final alpha = ((1.0 - t) * 255).round().clamp(0, 255);
      _textPainter.text = TextSpan(
        text: p.text,
        style: TextStyle(
          color: p.color.withAlpha(alpha),
          fontSize: 22,
          fontWeight: FontWeight.w800,
        ),
      );
      _textPainter.layout();
      _textPainter.paint(
        canvas,
        Offset(
          p.origin.dx - _textPainter.width / 2,
          p.origin.dy - 24 - (t * 48),
        ),
      );
    }
  }

  void _renderConfetti(Canvas canvas) {
    for (final c in _confetti) {
      final fade = (1.0 - c.elapsed / c.life).clamp(0.0, 1.0);
      _fxPaint.color = c.color.withAlpha((fade * 255).round());
      canvas.save();
      canvas.translate(c.x, c.y);
      canvas.rotate(c.rotation);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-5.5, -2.6, 11, 5.2),
          const Radius.circular(1.5),
        ),
        _fxPaint,
      );
      canvas.restore();
    }
  }

  Color _colorFor(int k, {bool hint = false, bool forceRed = false}) {
    if (hint) return const Color(0xff0079ff);
    if (forceRed || _controller.isRed(k)) {
      return _night ? const Color(0xffff7584) : const Color(0xffe53850);
    }
    return _arrowColors?[k] ??
        (_night
            ? const Color(0xffe5f2ff)
            : _controller.level.guide.isEmpty
            ? Colors.black
            : const Color(0xff0b2048));
  }

  void _drawArrow(
    Canvas c,
    _ArrowGeo shape,
    Color color, {
    bool hint = false,
    double reveal = 1.0,
  }) {
    final stem = shape.stem;
    final tip = shape.tip;
    _brush.style = PaintingStyle.stroke;
    if (reveal < 1) {
      _brush
        ..color = color
        ..strokeWidth = .237;
      if (shape.straight) {
        c.drawLine(
          shape.centers.first,
          Offset.lerp(shape.centers.first, shape.stemEnd, reveal)!,
          _brush,
        );
      } else {
        c.drawPath(shape.metric.extractPath(0, shape.length * reveal), _brush);
      }
      if (reveal > .72) {
        _brush.color = color.withAlpha((((reveal - .72) / .28) * 255).round());
        c.drawPath(tip, _brush..strokeWidth = .052);
        c.drawPath(tip, _brush..style = PaintingStyle.fill);
      }
      return;
    }
    if (hint) {
      _brush.color = const Color(0xffffcf32);
      c.drawPath(stem, _brush..strokeWidth = .78);
      c.drawPath(tip, _brush..strokeWidth = .43);
    }
    _brush.color = color;
    c.drawPath(stem, _brush..strokeWidth = .237);
    c.drawPath(tip, _brush..strokeWidth = .052);
    c.drawPath(tip, _brush..style = PaintingStyle.fill);
  }

  @visibleForTesting
  int get debugRevision => _revision;

  @visibleForTesting
  int get debugBatchRecordings => _recordings;

  @visibleForTesting
  int get debugGeometryBuilds => _paths.builds;

  @visibleForTesting
  bool get debugHasActiveMotion => hasActiveMotion;
}

class _BoardFit {
  _BoardFit(ShapeLevel b, Size s) {
    width = s.width;
    height = s.height;
    cell = b.boardScale * math.min(s.width / (b.w + .9), s.height / (b.h + .9));
    origin = Offset((s.width - cell * b.w) / 2, (s.height - cell * b.h) / 2);
  }
  late final double cell;
  late final Offset origin;
  late final double width, height;
  double exitDistance(_ArrowGeo geo) {
    final x = geo.head.dx + origin.dx / cell;
    final y = geo.head.dy + origin.dy / cell;
    if (geo.dir.dx < 0) return x;
    if (geo.dir.dy < 0) return y;
    return geo.dir.dx > 0 ? width / cell - x : height / cell - y;
  }
}

class _ArrowPathsCache {
  _ArrowPathsCache(this.level)
    : _still = List<_ArrowGeo?>.filled(level.paths.length, null);
  final ShapeLevel level;
  late final backdrop = ShapeBackdrop(level);
  final List<_ArrowGeo?> _still;
  int builds = 0;

  _ArrowGeo? at(int k) {
    final cached = _still[k];
    if (cached != null) return cached;
    final a = level.paths[k];
    if (a.length < 2) return null;
    builds++;
    return _still[k] = _ArrowGeo.make(level, a);
  }
}

class _ArrowGeo {
  _ArrowGeo(
    this.centers,
    this.dir,
    this.stemEnd,
    this.stem,
    this.tip,
    this.straight,
  );
  final List<Offset> centers;
  final Offset dir, stemEnd;
  final Path stem, tip;
  final bool straight;
  Offset get head => centers.last;
  late final ui.PathMetric metric = stem.computeMetrics().first;
  late final double length = straight
      ? (stemEnd - centers.first).distance
      : metric.length;

  static _ArrowGeo make(ShapeLevel b, List<int> cells) {
    final points = [for (final p in cells) Offset(p % b.w + .5, p ~/ b.w + .5)];
    final head = points.last;
    final dir = head - points[points.length - 2];
    final perp = Offset(-dir.dy, dir.dx);
    final end = head - dir * .175;
    final stem = Path()..moveTo(points.first.dx, points.first.dy);
    var straight = true;
    for (int j = 1; j < points.length - 1; j++) {
      final mid = points[j];
      final before = mid - points[j - 1];
      final after = points[j + 1] - mid;
      if (before == after) continue;
      straight = false;
      final left = mid - before * .235;
      final right = mid + after * .235;
      stem.lineTo(left.dx, left.dy);
      stem.quadraticBezierTo(mid.dx, mid.dy, right.dx, right.dy);
    }
    stem.lineTo(end.dx, end.dy);
    final base = head - dir * .243;
    final tip = Path()
      ..addPolygon([
        head + dir * .355,
        base + perp * .293,
        base - perp * .293,
      ], true);
    return _ArrowGeo(points, dir, end, stem, tip, straight);
  }
}

class _ActiveExit {
  _ActiveExit(this.totalCells, this.durationMs);
  final double totalCells;
  final double durationMs;
  double elapsedMs = 0;
}

class _ActiveBounce {
  _ActiveBounce({
    required this.arrowIndex,
    required this.hit,
    required this.durationMs,
    required this.approachMs,
    required this.ticket,
    required this.globalPos,
  });
  final int arrowIndex;
  final ShapeContact hit;
  final double durationMs;
  final double approachMs;
  final int ticket;
  final Offset globalPos;
  double elapsedMs = 0;
  bool struck = false;
}

class _FloatingPopup {
  _FloatingPopup({
    required this.text,
    required this.color,
    required this.origin,
  });
  static const double durationSec = 0.70;
  final String text;
  final Color color;
  final Offset origin;
  double elapsedSec = 0;
}

class _ConfettiParticle {
  _ConfettiParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.rotation,
    required this.vr,
    required this.color,
    required this.life,
  });
  double x, y, vx, vy, rotation, vr, life;
  double elapsed = 0;
  final Color color;
}
