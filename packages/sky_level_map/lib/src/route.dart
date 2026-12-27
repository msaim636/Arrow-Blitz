part of '../sky_level_map.dart';

// Coordinates are measured in the original 841 by 1870 artwork.
// The last 147 units are the navigation bar. Index 0 is always the
// current slot. The numbers displayed at the slots come from the host.
const double _designWidth = 841;
const double _trackHeight = 1723;
const double _footerHeight = 147;
const int _slots = 6;

class _Arc {
  const _Arc(this.a, this.b, this.c, this.d);

  final Offset a, b, c, d;

  Offset at(double t) {
    final u = 1 - t;
    return a * (u * u * u) +
        b * (3 * t * u * u) +
        c * (3 * t * t * u) +
        d * (t * t * t);
  }

  // Split a cubic at t so the road can end exactly underneath the final
  // available node, even while all the pieces are in motion.
  void addTo(Path path, double t) {
    final ab = Offset.lerp(a, b, t)!;
    final bc = Offset.lerp(b, c, t)!;
    final abc = Offset.lerp(ab, bc, t)!;
    final end = at(t);
    path.cubicTo(ab.dx, ab.dy, abc.dx, abc.dy, end.dx, end.dy);
  }
}

const _route = <_Arc>[
  _Arc(Offset(378, 1276), Offset(229, 1093), Offset(396, 1068),
      Offset(517, 1002)),
  _Arc(Offset(517, 1002), Offset(582, 951), Offset(639, 886), Offset(572, 801)),
  _Arc(Offset(572, 801), Offset(566, 696), Offset(482, 695), Offset(400, 607)),
  _Arc(Offset(400, 607), Offset(338, 552), Offset(167, 546), Offset(262, 405)),
  _Arc(Offset(262, 405), Offset(265, 303), Offset(408, 312), Offset(420, 213)),
  _Arc(Offset(420, 213), Offset(430, 153), Offset(551, 150), Offset(476, 18)),
];

Offset _position(double slot) {
  if (slot <= 0) return _route.first.a;
  if (slot >= _slots) return _route.last.d;
  return _route[slot.floor()].at(slot - slot.floor());
}

Path _path(double last) {
  final path = Path()..moveTo(_route.first.a.dx, _route.first.a.dy);
  for (int i = 0; i < _route.length && i < last; ++i) {
    _route[i].addTo(path, math.min(1.0, last - i));
  }
  return path;
}
