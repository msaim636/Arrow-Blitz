part of '../sky_level_map.dart';

/// Text stays live for every level number. A rounded stroke supplies the
/// extra weight of the reference lettering, without a second font file.
class _TextArt extends StatelessWidget {
  const _TextArt(
    this.caption, {
    required this.size,
    required this.weight,
    required this.shadow,
    required this.dy,
    this.color = Colors.white,
  });
  final String caption;
  final Color color, shadow;
  final double size, weight, dy;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      inherit: false,
      fontFamily: 'SkyNunito',
      package: 'sky_level_map',
      fontWeight: FontWeight.w700,
      fontSize: size,
      height: 1.14,
      color: color,
      letterSpacing: -size * .012,
    );
    return Transform.translate(
        offset: Offset(0, size * .077),
        child: Stack(alignment: Alignment.center, children: [
          if (dy > 0)
            Transform.translate(
                offset: Offset(0, dy),
                child: Text(
                  caption,
                  maxLines: 1,
                  softWrap: false,
                  textScaler: TextScaler.noScaling,
                  style: style.copyWith(
                    foreground: Paint()
                      ..color = shadow
                      ..maskFilter = MaskFilter.blur(BlurStyle.normal, dy * .44)
                      ..style = PaintingStyle.stroke
                      ..strokeJoin = StrokeJoin.round
                      ..strokeWidth = weight + dy * .6,
                  ),
                )),
          Text(caption,
              maxLines: 1,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: style.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeJoin = StrokeJoin.round
                  ..strokeWidth = weight
                  ..color = color,
              )),
          Text(caption,
              maxLines: 1,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: style),
        ]));
  }
}

class _PressTarget extends StatefulWidget {
  const _PressTarget(
      {super.key,
      required this.label,
      required this.onTap,
      required this.child,
      this.selected = false});
  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final bool selected;
  @override
  State<_PressTarget> createState() => _PressTargetState();
}

/// Optional global callback invoked whenever any button in `sky_level_map`
/// is pressed (used by host apps to play a UI click sound).
VoidCallback? skyLevelMapButtonTapSound;

class _PressTargetState extends State<_PressTarget> {
  bool _pressed = false;
  bool _focus = false;
  void _press(bool value) {
    if (mounted && value != _pressed) setState(() => _pressed = value);
  }

  void _handleTap() {
    final action = widget.onTap;
    if (action == null) return;
    skyLevelMapButtonTapSound?.call();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final tap = enabled ? _handleTap : null;
    return Semantics(
      label: widget.label,
      button: enabled || widget.selected,
      enabled: enabled,
      selected: widget.selected ? true : null,
      excludeSemantics: true,
      onTap: tap,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (intent) {
            tap?.call();
            return null;
          }),
        },
        onShowFocusHighlight: (value) => setState(() => _focus = value),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => _press(true) : null,
          onTapCancel: enabled ? () => _press(false) : null,
          onTapUp: enabled ? (_) => _press(false) : null,
          onTap: tap,
          child: AnimatedScale(
            scale: enabled && _pressed ? .955 : 1,
            duration: MediaQuery.of(context).disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 90),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: _focus
                    ? Border.all(color: const Color(0xff01439a), width: 2)
                    : null,
                borderRadius: BorderRadius.circular(22),
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class _Navigation extends StatelessWidget {
  const _Navigation(
      {required this.onMain,
      required this.onDaily,
      required this.onMe,
      required this.safe});
  final VoidCallback? onMain, onDaily, onMe;
  final EdgeInsets safe;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: Colors.white, boxShadow: [
        BoxShadow(
            blurRadius: 5, color: Color(0x1406599e), offset: Offset(0, -1))
      ]),
      child: Padding(
        padding: EdgeInsets.only(
            left: safe.left, right: safe.right, bottom: safe.bottom),
        child: LayoutBuilder(builder: (context, constraints) {
          final s = math.min(constraints.maxHeight / _footerHeight,
              constraints.maxWidth / _designWidth * 1.15);
          const labels = ['Main', 'Daily', 'Me'];
          final callbacks = [onMain, onDaily, onMe];
          return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (int i = 0; i < 3; ++i)
              Expanded(
                child: _PressTarget(
                  key: ValueKey('sky-${labels[i].toLowerCase()}'),
                  label: labels[i],
                  selected: i == 0,
                  onTap: callbacks[i],
                  child: Column(children: [
                    SizedBox(height: s * 14),
                    CustomPaint(
                        size: Size.square(60 * s), painter: _TabIcon(i)),
                    SizedBox(height: s * 5),
                    _TextArt(labels[i],
                        size: 29 * s,
                        weight: .65 * s,
                        color: i == 0
                            ? const Color(0xff178bff)
                            : const Color(0xff78808f),
                        shadow: Colors.transparent,
                        dy: 0),
                  ]),
                ),
              )
          ]);
        }),
      ),
    );
  }
}

class _TabIcon extends CustomPainter {
  const _TabIcon(this.index);
  final int index;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 60);
    final icon = index == 0
        ? _linear(0, 60, [0xff2e98ff, 0xff0076ff])
        : _linear(0, 60, [0xff808997, 0xff747c88]);
    final white = _paint(0xffffffff);
    if (index == 0) {
      canvas.drawPath(
          Path()
            ..moveTo(3, 28)
            ..lineTo(30, 4)
            ..lineTo(57, 28),
          icon
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5.1
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round);
      canvas.drawPath(
          Path()
            ..moveTo(7, 32)
            ..lineTo(30, 12)
            ..lineTo(53, 32)
            ..lineTo(53, 51)
            ..quadraticBezierTo(53, 56, 48, 56)
            ..lineTo(37, 56)
            ..lineTo(37, 42)
            ..quadraticBezierTo(37, 38, 33, 38)
            ..lineTo(27, 38)
            ..quadraticBezierTo(23, 38, 23, 42)
            ..lineTo(23, 56)
            ..lineTo(12, 56)
            ..quadraticBezierTo(7, 56, 7, 51)
            ..close(),
          icon..style = PaintingStyle.fill);
    } else if (index == 1) {
      RRect rounded(
              double x, double y, double width, double height, double r) =>
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, width, height), Radius.circular(r));
      canvas.drawRRect(rounded(2, 7, 56, 49, 10), icon);
      for (final x in [14.0, 40.0]) {
        canvas.drawRRect(rounded(x, 1, 5, 12, 3), icon);
      }
      canvas.drawRRect(rounded(7.4, 20, 45.2, 30.5, 6), white);
      final star = Path();
      for (int i = 0; i < 10; i++) {
        final p = Offset.fromDirection(
                -math.pi / 2 + i * math.pi / 5, i.isEven ? 9.0 : 5.2) +
            const Offset(30, 35);
        if (i == 0) {
          star.moveTo(p.dx, p.dy);
        } else {
          star.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(
          star..close(),
          icon
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeJoin = StrokeJoin.round);
    } else {
      canvas.drawCircle(const Offset(30, 30), 26.5, icon);
      canvas.drawCircle(const Offset(30, 24), 10, white);
      canvas.drawPath(
          Path()
            ..moveTo(14, 45)
            ..cubicTo(16, 34, 44, 34, 46, 45)
            ..quadraticBezierTo(30, 59, 14, 45)
            ..close(),
          white);
    }
  }

  @override
  bool shouldRepaint(_TabIcon oldDelegate) => oldDelegate.index != index;
}
