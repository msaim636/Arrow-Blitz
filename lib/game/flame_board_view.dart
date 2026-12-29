import 'dart:math' as math;

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';

import 'arrow_blitz_flame.dart';

/// Hosts a single stable [ArrowBlitzFlameGame] inside [GameWidget] with
/// unified pinch-zoom / pan transform and multi-touch tap disambiguation.
///
/// Pass an optional external [game] (e.g. in Rapid mode) to reuse one Flame
/// instance across successive boards without rebuilding [GameWidget].
class FlameBoardView extends StatefulWidget {
  const FlameBoardView({
    super.key,
    required this.controller,
    this.game,
    this.onCue,
    this.onBlocked,
    this.onRemoved,
    this.onBlockedAt,
    this.onRemovedAt,
    this.onCleared,
    this.arrowColors,
    this.enabled = true,
    this.paused = false,
    this.night = false,
    this.showControls = true,
    this.queueSafeFollowUp = true,
    this.autoExitRed = false,
  });

  final ShapeController controller;
  final ArrowBlitzFlameGame? game;
  final ValueChanged<ShapeCue>? onCue;
  final ValueChanged<int>? onBlocked;
  final ValueChanged<int>? onRemoved;
  final void Function(int index, Offset globalPosition)? onBlockedAt;
  final void Function(int index, Offset globalPosition)? onRemovedAt;
  final VoidCallback? onCleared;
  final Map<int, Color>? arrowColors;
  final bool enabled;
  final bool paused;
  final bool night;
  final bool showControls;
  final bool queueSafeFollowUp;
  final bool autoExitRed;

  @override
  State<FlameBoardView> createState() => _FlameBoardViewState();
}

class _FlameBoardViewState extends State<FlameBoardView> {
  final _view = TransformationController();
  late final AppLifecycleListener _lifecycle;
  late ArrowBlitzFlameGame _game;
  Size _size = Size.zero;
  int _touches = 0;
  int? _tapPointer;
  Offset _tapDownGlobal = Offset.zero;
  bool _tapOK = false;
  bool _tapMoved = false;
  bool _backgrounded = false;
  late GameWidget<ArrowBlitzFlameGame> _canvas;
  static const double _tapSlopSq = 18.0 * 18.0;

  void _bindGame() {
    _game = widget.game ?? _createGame();
    _canvas = GameWidget<ArrowBlitzFlameGame>(
      key: ObjectKey(_game),
      game: _game,
    );
    _wireCallbacks();
    _game.setHostPaused(_backgrounded || widget.paused);
  }

  void _setBackground(bool value) {
    _backgrounded = value;
    if (value) {
      _touches = 0;
      _tapPointer = null;
      _tapOK = false;
      _tapMoved = false;
    }
    _game.setHostPaused(value || widget.paused);
  }

  @override
  void initState() {
    super.initState();
    _bindGame();
    _lifecycle = AppLifecycleListener(
      onPause: () => _setBackground(true),
      onInactive: () => _setBackground(true),
      onHide: () => _setBackground(true),
      onResume: () => _setBackground(false),
    );
  }

  ArrowBlitzFlameGame _createGame() => ArrowBlitzFlameGame(
    controller: widget.controller,
    night: widget.night,
    enabled: widget.enabled,
    queueSafeFollowUp: widget.queueSafeFollowUp,
    autoExitRed: widget.autoExitRed,
    arrowColors: widget.arrowColors,
  );

  void _wireCallbacks() {
    _game
      ..onCue = widget.onCue
      ..onBlocked = widget.onBlocked
      ..onRemoved = widget.onRemoved
      ..onBlockedAt = widget.onBlockedAt
      ..onRemovedAt = widget.onRemovedAt
      ..onCleared = widget.onCleared
      ..onRequestZoomFit = () => _zoom(1, fit: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _game.updateConfig(
      night: widget.night,
      enabled: widget.enabled,
      queueSafeFollowUp: widget.queueSafeFollowUp,
      reducedMotion: MediaQuery.disableAnimationsOf(context),
      arrowColors: widget.arrowColors,
    );
  }

  @override
  void didUpdateWidget(FlameBoardView old) {
    super.didUpdateWidget(old);
    if (!identical(old.game, widget.game)) _bindGame();
    if (widget.paused || !identical(old.controller, widget.controller)) {
      _tapOK = false;
    }
    _wireCallbacks();
    _game.setHostPaused(_backgrounded || widget.paused);
    _game.attachController(
      widget.controller,
      arrowColors: widget.arrowColors,
      night: widget.night,
      enabled: widget.enabled,
      queueSafeFollowUp: widget.queueSafeFollowUp,
      reducedMotion: MediaQuery.disableAnimationsOf(context),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _view.dispose();
    super.dispose();
  }

  void _zoom(double factor, {bool fit = false}) {
    if (_size.isEmpty) return;
    final focus = _size.center(Offset.zero);
    final world = _view.toScene(focus);
    final z = fit
        ? 1.0
        : (_view.value.getMaxScaleOnAxis() * factor).clamp(1.0, 5.0);
    final x = (focus.dx - world.dx * z).clamp(_size.width * (1 - z), 0.0);
    final y = (focus.dy - world.dy * z).clamp(_size.height * (1 - z), 0.0);
    _view.value = Matrix4.identity()
      ..translateByDouble(x, y, 0.0, 1.0)
      ..scaleByDouble(z, z, 1.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final area = LayoutBuilder(
      builder: (context, box) {
        _size = box.biggest;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            final isFirst = _touches++ == 0;
            if (isFirst) {
              _tapPointer = e.pointer;
              _tapDownGlobal = e.position;
              _tapOK = true;
              _tapMoved = false;
            } else {
              _tapPointer = null;
              _tapOK = false;
              _tapMoved = true;
            }
          },
          onPointerMove: (e) {
            if (_tapPointer == e.pointer && !_tapMoved) {
              final delta = e.position - _tapDownGlobal;
              if (delta.distanceSquared > _tapSlopSq) {
                _tapMoved = true;
              }
            }
          },
          onPointerUp: (e) {
            _touches = math.max(0, _touches - 1);
            final shouldTap =
                _tapOK &&
                !_tapMoved &&
                _tapPointer == e.pointer &&
                !widget.paused &&
                widget.enabled;
            if (_tapPointer == e.pointer) _tapPointer = null;
            if (_touches == 0) {
              _tapOK = false;
              _tapMoved = false;
            }
            if (shouldTap && _game.isAttached) {
              final localPos = _game.renderBox.globalToLocal(e.position);
              _game.handleBoardTap(localPos, e.position);
            }
          },
          onPointerCancel: (e) {
            _touches = math.max(0, _touches - 1);
            if (_tapPointer == e.pointer) _tapPointer = null;
            _tapOK = false;
            _tapMoved = true;
          },
          child: InteractiveViewer(
            transformationController: _view,
            minScale: 1,
            maxScale: 5,
            child: RepaintBoundary(
              key: const ValueKey('flame-grid'),
              child: _canvas,
            ),
          ),
        );
      },
    );

    if (!widget.showControls) return area;

    final color = widget.night ? Colors.white : const Color(0xff165898);
    return Column(
      children: [
        Expanded(child: area),
        SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Zoom out',
                onPressed: () => _zoom(1 / 1.5),
                color: color,
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              Flexible(
                child: TextButton(
                  onPressed: () => _zoom(1, fit: true),
                  style: TextButton.styleFrom(foregroundColor: color),
                  child: Text(
                    widget.controller.level.name,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Fit board',
                onPressed: () => _zoom(1, fit: true),
                color: color,
                icon: const Icon(Icons.fit_screen_rounded),
              ),
              IconButton(
                tooltip: 'Zoom in',
                onPressed: () => _zoom(1.5),
                color: color,
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
