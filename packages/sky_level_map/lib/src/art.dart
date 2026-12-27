part of '../sky_level_map.dart';

int _argb(double alpha, int rgb) => ((alpha * 255).round() << 24) | rgb;

Paint _paint(int argb) => Paint()..color = Color(argb);
Paint _glow(int argb, double blur) =>
    _paint(argb)..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);

Paint _linear(double y1, double y2, List<int> colors,
        [List<double>? stops, double dx = 0]) =>
    Paint()
      ..shader = ui.Gradient.linear(
          Offset(-dx, y1),
          Offset(dx, y2),
          colors.map(Color.new).toList(),
          stops ??
              List.generate(colors.length, (i) => i / (colors.length - 1)));

class _Road extends CustomPainter {
  const _Road(this.last);
  final double last;
  @override
  void paint(Canvas canvas, Size size) {
    if (last <= 0) return;
    canvas.save();
    canvas.scale(size.width / _designWidth, size.height / _trackHeight);
    final path = _path(last);
    void line(double width, Paint paint, [double dy = 0]) {
      canvas.drawPath(
          dy == 0 ? path : path.shift(Offset(3, dy)),
          paint
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = width);
    }

    // The upper end disappears into the cloud. Narrower concentric
    // strokes make the raised, translucent rails on both edges.
    Paint frost(int color) =>
        _linear(49, 128, [color & 0x00ffffff, color], [0, 1]);
    line(
        80,
        frost(0x392782d3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 19),
        25);
    line(
        78,
        frost(0x443fa5ef)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        9);
    line(81, frost(0xa5c8ecff));
    line(77, frost(0xe7ffffff));
    line(62, frost(0xf2d1f2ff));
    line(59, frost(0xf1b3e8ff));
    line(
        52,
        frost(0xf1a7e4ff)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    line(
        41,
        frost(0xd990d9ff)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Road oldDelegate) => last != oldDelegate.last;
}

// A genuine rounded, point-up hexagon. The slight flattening matches the
// perspective of the pieces in the art.
Path _hex(double r, {double y = 0}) {
  final points = <Offset>[
    Offset(0, y - r * 1.06),
    Offset(r, y - r * .53),
    Offset(r, y + r * .53),
    Offset(0, y + r * 1.06),
    Offset(-r, y + r * .53),
    Offset(-r, y - r * .53)
  ];
  final shape = Path();
  for (int i = 0; i < 6; i++) {
    final p = points[i];
    final before = Offset.lerp(p, points[(i + 5) % 6], .197)!;
    final after = Offset.lerp(p, points[(i + 1) % 6], .197)!;
    if (i == 0) {
      shape.moveTo(before.dx, before.dy);
    } else {
      shape.lineTo(before.dx, before.dy);
    }
    shape.quadraticBezierTo(p.dx, p.dy, after.dx, after.dy);
  }
  return shape..close();
}

void _sparkle(Canvas canvas, double x, double y, double radius) {
  canvas.save();
  canvas.translate(x, y);
  canvas.scale(radius / 21);
  canvas.drawCircle(Offset.zero, 17, _glow(0xabffca25, 9));
  final star = Path()..moveTo(0, -25);
  for (int i = 0; i < 4; i++) {
    const handles = [
      Offset(0, -25),
      Offset(23, 0),
      Offset(0, 25),
      Offset(-23, 0)
    ];
    final a = handles[i], b = handles[(i + 1) % 4];
    star.cubicTo(a.dx * .28, a.dy * .28, b.dx * .28, b.dy * .28, b.dx, b.dy);
  }
  star.close();
  canvas.drawPath(
      star,
      _paint(0xfffffff3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
  canvas.drawPath(star, _paint(0xffffdb21));
  canvas.scale(.46);
  canvas.drawPath(star, _paint(0xfffffff1));
  canvas.restore();
}

class _Gem extends CustomPainter {
  const _Gem(this.focus);
  final double focus;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width * .5, size.height * .5);
    canvas.scale(size.width / (170 + 87 * focus));
    final r = 68 + focus * 36;
    final lip = 11 + 2 * focus;
    final front = _hex(r);
    final back = _hex(r, y: lip);
    canvas.drawPath(back.shift(const Offset(4, 18)), _glow(0x833695eb, 18));
    canvas.drawPath(back.shift(const Offset(0, 5)), _glow(0x9b0578df, 7));
    if (focus > 0) {
      canvas.drawPath(front, _glow(_argb(.58 * focus, 0xffdd6c), 22));
    }
    canvas.drawPath(
        back,
        _linear(
            -r,
            r,
            [
              0xffc6f1ff,
              0xff8ed9ff,
              0xff61bcff,
              0xffb6e8ff,
            ],
            [0, .5, .89, 1],
            14));
    if (focus > 0) {
      canvas.drawPath(
          back,
          _linear(-r, r, [
            _argb(focus, 0xffefa3),
            _argb(focus, 0xffa81c),
            _argb(focus, 0xffd455),
          ], [
            0,
            .89,
            1
          ]));
    }
    canvas.drawPath(_hex(r - 2, y: lip * .32), _glow(0x44004f9c, 2));
    canvas.drawPath(
        front, _linear(-r, r, [0xffffffff, 0xfff7feff, 0xffc7ebff]));
    if (focus > 0) {
      canvas.drawPath(
          front,
          _linear(-r, r, [
            _argb(focus, 0xffed9c),
            _argb(focus, 0xffc044),
            _argb(focus, 0xffd25b),
          ], [
            0,
            .34,
            1
          ]));
      canvas.drawPath(
          _hex(r - 5 * focus),
          _linear(-r, r, [
            _argb(focus, 0xffffff),
            _argb(focus, 0xfffcff),
            _argb(focus, 0xd8edff)
          ], [
            0,
            .84,
            1
          ]));
    }
    final faceR = r - 8.6 - focus * 6.7;
    canvas.drawPath(
        _hex(faceR + 1.9), _linear(-r, r, [0xb7ffffff, 0x5fbae5ff]));
    canvas.drawPath(
        _hex(faceR),
        _linear(-r, r, [0xffe9faff, 0xffbbe7ff, 0xff8ad2ff, 0xff79c8ff],
            [0, .32, .70, 1], 12));
    if (focus > 0) {
      canvas.drawPath(
          _hex(faceR),
          _linear(
              -r,
              r,
              [
                _argb(focus, 0x87d0ff),
                _argb(focus, 0x439eff),
                _argb(focus, 0x057aff),
                _argb(focus, 0x0055e4),
              ],
              [.03, .31, .65, .97],
              16));
    }
    canvas.drawPath(
        _hex(faceR - 5),
        _linear(-r, r, [0x99ffffff, 0x06ffffff, 0x100074ff], [0, .38, 1])
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    canvas.drawPath(
        _hex(faceR - 4),
        _linear(-r, r, [0x00ffffff, 0x003d9eff, 0x296bb4ff], [0, .65, 1])
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5);
    canvas.drawPath(
        _hex(faceR - 2),
        _linear(-r, r, [0x24ffffff, 0x00d9f2ff, 0x290084f0], [0, .54, 1])
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8));
    if (focus > .1) {
      _sparkle(canvas, -r - 3, 0, 19 * focus);
      _sparkle(canvas, r * .61, -r * .84, 20 * focus);
      _sparkle(canvas, r * .75, r * .72, 20 * focus);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Gem oldDelegate) => focus != oldDelegate.focus;
}

class _StartArt extends CustomPainter {
  const _StartArt();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 631, size.height / 144);
    RRect pill(double top, double bottom, [double inset = 0]) =>
        RRect.fromRectAndRadius(Rect.fromLTRB(inset, top, 631 - inset, bottom),
            const Radius.circular(80));
    canvas.drawRRect(pill(15, 155), _glow(0x790c82df, 18));
    canvas.drawRRect(pill(21, 146), _glow(0x5c0066e2, 9));
    canvas.drawRRect(
        pill(11, 144),
        _linear(0, 144, [0xff60caff, 0xff0069e3, 0xff004ed2, 0xff0072ed],
            [0, .55, .92, 1]));
    canvas.drawRRect(
        pill(0, 133),
        _linear(0, 133, [0xffffffff, 0xff47aeff, 0xff0683ff, 0xff0073f3],
            [0, .16, .65, 1]));
    canvas.drawRRect(
        pill(3.6, 130, 3.5),
        _linear(0, 133, [0xff4dbbff, 0xff178bff, 0xff006bf1, 0xff0050d9],
            [0, .26, .61, 1]));
    canvas.drawRRect(
        pill(2.5, 130, 3.5),
        _linear(0, 133, [0xe0ffffff, 0x20d1edff, 0x00178cff], [0, .075, .54])
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    canvas.drawRRect(
        pill(5, 130, 6),
        _linear(0, 130, [0x88a2dcff, 0x0070bfff, 0x1f0046db], [0, .25, 1])
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
    final triangle = Path()
      ..moveTo(143, 48)
      ..quadraticBezierTo(143, 36, 154, 41)
      ..lineTo(186, 59)
      ..quadraticBezierTo(196, 66, 186, 73)
      ..lineTo(154, 92)
      ..quadraticBezierTo(143, 97, 143, 85)
      ..close();
    canvas.drawPath(triangle.shift(const Offset(0, 4)), _glow(0x9900268b, 2.5));
    canvas.drawPath(triangle.shift(const Offset(0, 1.4)), _paint(0xffb8d9ff));
    canvas.drawPath(triangle, _linear(40, 94, [0xffffffff, 0xfff7fbff]));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StartArt oldDelegate) => false;
}
