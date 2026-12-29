part of '../arrowblitz_ui.dart';

const _package = 'arrowblitz_ui';
const _ink = Color(0xff0b376b);
const _blue = Color(0xff0879e8);
const _white = Colors.white;
const _sky = AssetImage('assets/meadow.png', package: _package);
const _clouds = AssetImage('assets/clouds.png', package: _package);
const _tabs = AssetImage('assets/tabs.png', package: _package);
const _art = AssetImage('assets/icons.png', package: _package);

/// Start after the first rendered frame, outside all tap handlers.
/// Leave results and tutorial art for the routes that use them.
Future<void> precacheArrowBlitzMenu(BuildContext context) => Future.wait([
      for (final image in [_sky, _art, _tabs]) precacheImage(image, context),
    ]);

/// Optional full warm-up for hosts that explicitly want it.
Future<void> precacheArrowBlitz(BuildContext context) => Future.wait([
      for (final source in [
        _clouds,
        _art,
        _tabs,
        _sky,
        _resultsArt,
        _tutorialArt
      ])
        precacheImage(source, context),
    ]);

enum _Symbol { turn, map, timer, pilot }

class _Sprite extends StatelessWidget {
  const _Sprite(this.symbol, this.size);
  final _Symbol symbol;
  final double size;

  @override
  Widget build(BuildContext context) {
    const rects = <Rect>[
      Rect.fromLTRB(39, 65, 582, 588),
      Rect.fromLTRB(624, 43, 1246, 565),
      Rect.fromLTRB(48, 634, 566, 1249),
      Rect.fromLTRB(647, 634, 1195, 1248),
    ];
    final rect = rects[symbol.index];
    return SizedBox.square(
      dimension: size,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: rect.width,
          height: rect.height,
          child: Stack(
            clipBehavior: Clip.antiAlias,
            children: [
              Positioned(
                left: -rect.left,
                top: -rect.top,
                width: 1254,
                height: 1254,
                child: const Image(
                  image: _art,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

TextStyle _type(
  double size,
  Color color, {
  bool title = false,
  double spacing = 0,
}) =>
    TextStyle(
      inherit: false,
      fontFamily: title ? 'SkyTitle' : 'SkyBody',
      package: _package,
      fontSize: size,
      color: color,
      letterSpacing: spacing,
      height: 1.15,
      fontWeight: title ? FontWeight.w400 : FontWeight.w700,
    );

Widget _text(
  String label,
  double size, {
  Color color = _ink,
  bool title = false,
  double tracking = 0,
  bool shaded = false,
}) =>
    FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        textScaler: TextScaler.noScaling,
        style: _type(size, color, title: title, spacing: tracking).copyWith(
          shadows: shaded
              ? [
                  Shadow(
                    color: const Color(0x48004096),
                    offset: Offset(0, size * .055),
                    blurRadius: 1.2,
                  ),
                ]
              : null,
        ),
      ),
    );

/// A single wordmark rendered from font glyphs. Decorative strokes are
/// confined to the letter edges.
class _Head extends StatelessWidget {
  const _Head(this.text, this.size, {this.gold = '', this.slant = false});
  final String text, gold;
  final double size;
  final bool slant;
  @override
  Widget build(BuildContext context) {
    Widget layer(int kind) {
      Widget word(String value, bool warm) {
        final type = _type(
          size,
          Colors.white,
          title: true,
          spacing: -size * .021,
        );
        if (kind == 2) {
          return ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: warm
                  ? const [
                      Color(0xfffff193),
                      Color(0xffffd323),
                      Color(0xffffa111),
                    ]
                  : const [Colors.white, Color(0xfffcffff), Color(0xffbbebff)],
              stops: const [.19, .54, .86],
            ).createShader(rect),
            child: Text(
              value,
              style: type,
              softWrap: false,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
            ),
          );
        }
        return Text(
          value,
          maxLines: 1,
          softWrap: false,
          textScaler: TextScaler.noScaling,
          style: type.copyWith(
            foreground: Paint()
              ..strokeJoin = StrokeJoin.round
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * (kind == 0 ? .136 : .12)
              ..color =
                  kind == 0 ? const Color(0xff053786) : const Color(0xff0965c6),
            shadows: kind == 0
                ? [
                    Shadow(
                      color: const Color(0x52075c9d),
                      blurRadius: size * .10,
                      offset: Offset(0, size * .085),
                    ),
                  ]
                : null,
          ),
        );
      }

      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          word(text, false),
          if (gold.isNotEmpty && text.endsWith(' '))
            SizedBox(width: size * .08),
          if (gold.isNotEmpty) word(gold, true)
        ],
      );
    }

    return RepaintBoundary(
      child: Semantics(
        label: text + gold,
        excludeSemantics: true,
        header: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: size * .125,
              vertical: size * .104,
            ),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()..setEntry(0, 1, slant ? -.095 : 0),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Transform.translate(
                    offset: Offset(0, size * .060),
                    child: layer(0),
                  ),
                  layer(1),
                  layer(2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Tint { ice, blue, sun, navy }

Widget _surface({
  required Widget child,
  double radius = 24,
  _Tint tint = _Tint.ice,
  double lift = 4,
  double border = 1.8,
  Color? override,
}) {
  final (top, base, under, edge) = switch (tint) {
    _Tint.ice => (0xffffffff, 0xffecf8ff, 0xffa0d9fc, 0xfffdffff),
    _Tint.blue => (0xff32a6ff, 0xff0462ed, 0xff064cbd, 0xffd1f5ff),
    _Tint.sun => (0xffffca35, 0xffff850f, 0xffdb590a, 0xfffff6cd),
    _Tint.navy => (0xff235288, 0xff193963, 0xff102651, 0xff6398ce),
  };
  final shape = BorderRadius.circular(radius);
  return DecoratedBox(
    decoration: BoxDecoration(
      color: Color(under),
      borderRadius: shape,
      boxShadow: [
        BoxShadow(
          color: const Color(0x300660b0),
          blurRadius: lift * 1.2,
          offset: Offset(0, lift * 1.1 + 1),
        ),
        BoxShadow(color: Color(under), offset: Offset(0, lift)),
      ],
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        border:
            border > 0 ? Border.all(color: Color(edge), width: border) : null,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [override ?? Color(top), override ?? Color(base)],
        ),
      ),
      child: child,
    ),
  );
}

/// Optional global callback invoked whenever any button in `arrowblitz_ui`
/// is pressed (used by host apps to play a UI click sound).
VoidCallback? arrowBlitzButtonTapSound;

class _Tap extends StatefulWidget {
  const _Tap({
    super.key,
    required this.label,
    required this.go,
    required this.child,
    this.toggled,
  });
  final String label;
  final VoidCallback? go;
  final bool? toggled;
  final Widget child;
  @override
  State<_Tap> createState() => _TapState();
}

class _TapState extends State<_Tap> {
  int? _pointer;
  void _release(int pointer) {
    if (mounted && _pointer == pointer) setState(() => _pointer = null);
  }

  @override
  void didUpdateWidget(_Tap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.go == null) _pointer = null;
  }

  void _handleTap() {
    final action = widget.go;
    if (action == null) return;
    arrowBlitzButtonTapSound?.call();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final down = _pointer != null;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final tap = widget.go == null ? null : _handleTap;
    return Semantics(
      label: widget.label,
      button: widget.toggled == null,
      onTap: tap,
      toggled: widget.toggled,
      enabled: widget.go != null,
      excludeSemantics: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        // Visual response only. InkWell remains the single action recognizer.
        onPointerDown: (e) {
          if (widget.go == null || _pointer != null || e.buttons != 1) return;
          setState(() => _pointer = e.pointer);
        },
        onPointerUp: (e) => _release(e.pointer),
        onPointerCancel: (e) => _release(e.pointer),
        child: AnimatedScale(
          scale: down ? .969 : 1.0,
          duration: down || reduced
              ? Duration.zero
              : const Duration(milliseconds: 40),
          curve: Curves.easeOut,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(23),
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              focusColor: const Color(0x50ffdf4a),
              onTapCancel: () {
                final id = _pointer;
                if (id != null) _release(id);
              },
              onTap: tap,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

Widget _round(
  IconData icon,
  String label,
  VoidCallback call, {
  double diameter = 44,
}) {
  return SizedBox.square(
    dimension: math.max(48.0, diameter),
    child: _Tap(
      key: ValueKey('ab-${label.toLowerCase()}'),
      label: label,
      go: call,
      child: Center(
        child: SizedBox.square(
          dimension: diameter,
          child: _surface(
            radius: diameter * .5,
            lift: 3,
            border: 1.6,
            child: Icon(
              icon,
              size: diameter * .56,
              color: const Color(0xff0962c9),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _tag(
  List<Widget> children, {
  Color fill = const Color(0xffddf1ff),
  double height = 30,
  double pad = 12,
}) {
  return Container(
    height: height,
    padding: EdgeInsets.symmetric(horizontal: pad),
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(height / 2),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: children,
      ),
    ),
  );
}

class _World extends StatelessWidget {
  const _World({
    required this.child,
    this.drop = 1,
    this.night = false,
    this.background = _sky,
    this.coverWide = false,
  });
  final Widget child;
  final AssetImage background;
  final bool coverWide;
  final double drop;
  final bool night;
  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: Material(
          color: const Color(0xff62c8fc),
          child: LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth, h = c.maxHeight;
              final wide = coverWide && w > h * .75;
              final sceneWidth = wide ? w : math.min(w, h * .75);
              return Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0xff32adfa),
                                Color(0xff96eaff),
                                Color(0xffeffaff),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          left: (w - sceneWidth) * .5,
                          width: sceneWidth,
                          height: h * drop,
                          child: RepaintBoundary(
                            child: Image(
                              image: background,
                              excludeFromSemantics: true,
                              fit: wide ? BoxFit.cover : BoxFit.fill,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                        ),
                        if (night) const ColoredBox(color: Color(0xb4082050)),
                      ],
                    ),
                  ),
                  SafeArea(child: child),
                ],
              );
            },
          ),
        ),
      );
}

/// The menu is authored at 390 layout units. On short phones text and
/// controls retain their sizes and the page scrolls instead of clipping.
class _Page extends StatelessWidget {
  const _Page({required this.builder, this.night = false, this.drop = 1});
  final Widget Function(double height) builder;
  final double drop;
  final bool night;
  @override
  Widget build(BuildContext context) => _World(
        night: night,
        drop: drop,
        child: LayoutBuilder(
          builder: (context, c) {
            final unit = math.min(
              1.42,
              math.min(c.maxWidth / 390, math.max(.855, c.maxHeight / 735)),
            );
            final height = math.max(730.0, c.maxHeight / unit);
            return SingleChildScrollView(
              child: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: 390 * unit,
                  height: height * unit,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: 390,
                      height: height,
                      child: builder(height),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
}

Widget _middle(double y, double h, Widget child, {double width = 344}) =>
    Positioned(
      top: y - h * .5,
      width: width,
      left: (390 - width) * .5,
      height: h,
      child: child,
    );
