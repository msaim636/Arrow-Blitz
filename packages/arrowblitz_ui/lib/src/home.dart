part of '../arrowblitz_ui.dart';

enum ArrowBlitzTab { home, mode, profile }

/// The supplied callback brings a secondary tab back to Home.
typedef ArrowBlitzTabBuilder = Widget Function(
    BuildContext context, VoidCallback goHome);

/// This widget owns the three menu tabs. Push the map and gameplay over
/// this route so navigating back restores the tab the player came from.
class ArrowBlitzHome extends StatefulWidget {
  const ArrowBlitzHome({
    super.key,
    required this.modesBuilder,
    required this.profileBuilder,
    this.onSettings,
    this.onTabChanged,
    this.initialTab = ArrowBlitzTab.home,
    this.night = false,
  });

  final ArrowBlitzTabBuilder modesBuilder, profileBuilder;
  final VoidCallback? onSettings;
  final ValueChanged<ArrowBlitzTab>? onTabChanged;
  final ArrowBlitzTab initialTab;
  final bool night;

  @override
  State<ArrowBlitzHome> createState() => _ArrowBlitzHomeState();
}

class _ArrowBlitzHomeState extends State<ArrowBlitzHome> {
  late ArrowBlitzTab _tab = widget.initialTab;

  void _select(ArrowBlitzTab next) {
    if (next == _tab) return;
    setState(() => _tab = next);
    widget.onTabChanged?.call(next);
  }

  void _home() => _select(ArrowBlitzTab.home);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return PopScope<Object?>(
        canPop: _tab == ArrowBlitzTab.home,
        onPopInvokedWithResult: (popped, result) {
          if (!popped && mounted) _home();
        },
        child: Directionality(
            textDirection: TextDirection.ltr,
            child: LayoutBuilder(builder: (context, c) {
              final safe = media.padding;
              final short = c.maxHeight < 490;
              final margin = short ? 6.0 : 14.0;
              final width = math.min(510.0,
                  math.max(0.0, c.maxWidth - safe.horizontal - margin * 2));
              final barHeight =
                  short ? 62.0 : (width * .241).clamp(75.0, 96.0).toDouble();
              final offset = safe.bottom + margin;
              final bottom = offset + barHeight + (short ? 6 : 10);
              final body = switch (_tab) {
                ArrowBlitzTab.home => _Start(
                    onPlay: () => _select(ArrowBlitzTab.mode),
                    night: widget.night),
                ArrowBlitzTab.mode => Builder(
                    builder: (context) => widget.modesBuilder(context, _home)),
                ArrowBlitzTab.profile => Builder(
                    builder: (context) =>
                        widget.profileBuilder(context, _home)),
              };
              return Stack(fit: StackFit.expand, children: [
                MediaQuery(
                    data:
                        media.copyWith(padding: safe.copyWith(bottom: bottom)),
                    child: AnimatedSwitcher(
                      duration: media.disableAnimations
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, anim) {
                        if (child.key == ValueKey(_tab)) {
                          return FadeTransition(
                            opacity: anim,
                            child: RepaintBoundary(child: child),
                          );
                        }
                        return RepaintBoundary(child: child);
                      },
                      layoutBuilder: (active, old) => Stack(
                          fit: StackFit.expand,
                          children: [
                            for (final item in old) IgnorePointer(child: item),
                            if (active != null) active
                          ]),
                      child: KeyedSubtree(key: ValueKey(_tab), child: body),
                    )),
                Positioned(
                    bottom: offset,
                    left:
                        safe.left + (c.maxWidth - safe.horizontal - width) * .5,
                    width: width,
                    height: barHeight,
                    child: ArrowBlitzBottomBar(
                        selected: _tab,
                        onSelected: _select,
                        night: widget.night)),
              ]);
            })));
  }
}

class _Start extends StatelessWidget {
  const _Start({required this.onPlay, required this.night});
  final VoidCallback onPlay;
  final bool night;
  @override
  Widget build(BuildContext context) => _World(
      night: night,
      background: _clouds,
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        final scale = math.min(1.45, math.min(w / 390, h / 465));
        final titleY = h * .515;
        final spread = math.min(h / 695, scale);
        final emblem = math.min(125 * scale, h * .2);
        final emblemY = titleY - math.min(h * .18, 112 * scale);
        final playHeight = math.min(h * .225, math.max(50.0, 73 * scale));
        final playWidth = math.min(w * .76, math.max(170.0, 245 * scale));
        final playCenter = math.min(h - playHeight * .5 - 4,
            titleY + math.max(75 * scale, math.min(188 * scale, h * .237)));
        Widget at(String id, double y, double width, double height,
                Widget item) =>
            Positioned(
                key: ValueKey('ab-box-$id'),
                left: (w - width) * .5,
                top: y - height * .5,
                width: width,
                height: height,
                child: item);
        return Stack(children: [
          at('emblem', emblemY, emblem, emblem,
              const _Sprite(_Symbol.turn, 125)),
          at('wordmark', titleY, 364 * scale, 102 * scale,
              const _Head('Arrow', 81, gold: 'Blitz', slant: true)),
          if (h >= 345)
            at(
                'tagline',
                titleY + math.min(h * .097, 60 * scale),
                338 * scale,
                25 * scale,
                _text('THE TOUGHEST ARROW PUZZLE', 13.2 * scale,
                    tracking: 1.48 * scale,
                    color: night ? _white : const Color(0xff104679))),
          at(
              'play',
              playCenter,
              playWidth,
              playHeight,
              _Tap(
                  key: const ValueKey('ab-play'),
                  label: 'Play',
                  go: onPlay,
                  child: _PlayButton(scale: math.max(.68, spread)))),
        ]);
      }));
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.scale});
  final double scale;
  @override
  Widget build(BuildContext context) {
    final capsule = BorderRadius.circular(90);
    return DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: capsule,
            color: const Color(0xff0754c7),
            boxShadow: [
              BoxShadow(
                  color: const Color(0x51033596),
                  blurRadius: 17 * scale,
                  offset: Offset(0, 11 * scale)),
              BoxShadow(
                  color: const Color(0xff0446b7),
                  offset: Offset(0, 5.6 * scale)),
            ]),
        child: DecoratedBox(
            decoration: BoxDecoration(
                borderRadius: capsule,
                border: Border.all(
                    color: const Color(0xfff9feff), width: 3 * scale),
                gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xff47baff),
                      Color(0xff0989ff),
                      Color(0xff0364ed),
                      Color(0xff0352dd)
                    ],
                    stops: [
                      0,
                      .28,
                      .73,
                      1
                    ])),
            child: Center(
                child: FractionallySizedBox(
                    heightFactor: .76,
                    widthFactor: .89,
                    child: FittedBox(
                        fit: BoxFit.contain,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.play_arrow_rounded,
                              size: 51,
                              color: Color(0xffffdc41),
                              shadows: [
                                Shadow(
                                    color: Color(0xfff49e09),
                                    offset: Offset(0, 1.5)),
                                Shadow(
                                    color: Color(0xa2043788),
                                    blurRadius: 4,
                                    offset: Offset(0, 3))
                              ]),
                          const SizedBox(width: 5),
                          _text('Play', 41,
                              title: true, color: _white, shaded: true),
                          const SizedBox(width: 14),
                        ]))))));
  }
}

/// Use directly only when the host already supplies a tab controller.
class ArrowBlitzBottomBar extends StatelessWidget {
  const ArrowBlitzBottomBar(
      {super.key,
      required this.selected,
      required this.onSelected,
      this.night = false});
  final ArrowBlitzTab selected;
  final ValueChanged<ArrowBlitzTab> onSelected;
  final bool night;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final height = c.hasBoundedHeight ? math.min(c.maxHeight, 96.0) : 82.0;
        final unit = height / 82;
        return SizedBox(
            height: height,
            child: _surface(
                tint: night ? _Tint.navy : _Tint.ice,
                lift: 4 * unit,
                border: 2 * unit,
                radius: 30 * unit,
                child: Padding(
                    padding: EdgeInsets.all(5 * unit),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final item in ArrowBlitzTab.values)
                            Expanded(child: _slot(context, item, unit)),
                        ]))));
      });

  Widget _slot(BuildContext context, ArrowBlitzTab item, double unit) {
    const labels = ['Home', 'Mode', 'Profile'];
    final label = labels[item.index], chosen = selected == item;
    final duration = MediaQuery.of(context).disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 160);
    return Semantics(
        selected: chosen,
        container: true,
        child: _Tap(
            key: ValueKey('ab-tab-${item.name}'),
            label: label,
            go: () => onSelected(item),
            child: Stack(fit: StackFit.expand, children: [
              AnimatedOpacity(
                  opacity: chosen ? 1 : 0,
                  duration: duration,
                  child: _surface(
                      tint: _Tint.blue,
                      lift: 1.7 * unit,
                      border: 1.0 * unit,
                      radius: 25 * unit,
                      child: const SizedBox.expand())),
              Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox.square(
                    dimension: 41 * unit,
                    child: AnimatedScale(
                        duration: duration,
                        curve: Curves.easeOut,
                        scale: chosen ? 1 : .87,
                        child: _NavIcon(item))),
                SizedBox(height: 1.2 * unit),
                _text(label, 16.3 * unit,
                    title: true,
                    color: chosen || night ? _white : const Color(0xff174677),
                    shaded: chosen),
              ])),
            ])));
  }
}

/// Display each isolated model at its own measured position in the atlas.
class _NavIcon extends StatelessWidget {
  const _NavIcon(this.tab);
  final ArrowBlitzTab tab;
  @override
  Widget build(BuildContext context) {
    final center = const [361.0, 1086.0, 1795.0][tab.index];
    return FittedBox(
        fit: BoxFit.contain,
        child: SizedBox.square(
            dimension: 544,
            child: Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(
                  top: -90,
                  left: 272 - center,
                  width: 2172,
                  height: 724,
                  child: const Image(
                      image: _tabs,
                      filterQuality: FilterQuality.medium,
                      excludeFromSemantics: true))
            ])));
  }
}
