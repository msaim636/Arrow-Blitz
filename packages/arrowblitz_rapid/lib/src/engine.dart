part of '../arrowblitz_rapid.dart';

class RapidPack {
  static const version = 'sky-rapid-1';
  static const asset = 'packages/arrowblitz_rapid/assets/rapid.json';
  static Future<RapidPack>? _cache;
  static Future<RapidPack> load() =>
      _cache ??= rootBundle.loadString(asset).then(decode);
  final List<RapidLevel> levels;
  RapidPack._(this.levels);

  static RapidPack decode(String text) {
    final root = jsonDecode(text) as Map<String, dynamic>;
    if (root['schema'] != 1 || root['pack'] != version) {
      throw const FormatException('Unsupported Rapid Fire pack');
    }
    final data = root['levels'] as List;
    final result = List<RapidLevel>.generate(data.length, (i) {
      final level = RapidLevel._(data[i] as Map<String, dynamic>);
      if (level.paths.length != 16 ||
          level.id != i + 1 ||
          level.mask.length != level.w * level.h ||
          level.w < 2 ||
          level.h < 2) {
        throw FormatException('Invalid Rapid board at index $i');
      }
      return level;
    });
    if (result.length != 250) {
      throw const FormatException('Expected 250 Rapid boards');
    }
    return RapidPack._(List.unmodifiable(result));
  }

  RapidLevel level(int id) {
    RangeError.checkValueInInterval(id, 1, levels.length, 'level');
    return levels[id - 1];
  }
}

class RapidLevel {
  final int id, w, h;
  final String name, kind, mask;

  /// Each path follows unit steps from tail to head. Cell ID = y * w + x.
  final List<List<int>> paths;
  RapidLevel._(Map<String, dynamic> m)
    : id = m['id'],
      w = m['w'],
      h = m['h'],
      name = m['name'],
      kind = m['kind'],
      mask = m['mask'],
      paths = List<List<int>>.unmodifiable(
        (m['arrows'] as List).map((a) => List<int>.unmodifiable(a as List)),
      );

  int tone(int p) => mask.codeUnitAt(p) - 48;
}

enum RapidMove { ignored, blocked, removed, cleared }

class RapidController extends ChangeNotifier {
  final RapidLevel level;
  late final List<int> _owner = List<int>.filled(level.w * level.h, -1);
  final List<int> _history = [];
  int? _hint;
  int _round = 0;
  int get round => _round;
  int? get hint => _hint;
  int get remaining => level.paths.length - _history.length;
  bool get cleared => remaining == 0;
  RapidController(this.level) {
    _start();
  }

  void _start() {
    _round++;
    _hint = null;
    _history.clear();
    _owner.fillRange(0, _owner.length, -1);
    for (var k = 0; k < level.paths.length; k++) {
      for (final p in level.paths[k]) {
        _owner[p] = k;
      }
    }
  }

  void reset() {
    _start();
    notifyListeners();
  }

  int? ownerAt(int x, int y) {
    if (x < 0 || x >= level.w || y < 0 || y >= level.h) return null;
    final k = _owner[y * level.w + x];
    return k == -1 ? null : k;
  }

  bool active(int k) =>
      k >= 0 && k < level.paths.length && _owner[level.paths[k].first] == k;

  /// Skip transparent cells and removed paths. Stop only at a blocker or
  /// the rectangular board edge. Never use a linear-index row wrap.
  int? firstBlocker(int k) {
    if (!active(k)) return null;
    final a = level.paths[k], w = level.w, h = level.h;
    final d = a.last - a[a.length - 2];
    final dx = d.abs() == 1 ? d : 0, dy = d ~/ w;
    var x = a.last % w + dx, y = a.last ~/ w + dy;
    while (x >= 0 && x < w && y >= 0 && y < h) {
      final id = _owner[x + w * y];
      if (id != -1) return id;
      x += dx;
      y += dy;
    }
    return null;
  }

  bool isFree(int k) => active(k) && firstBlocker(k) == null;
  Iterable<int> get moves sync* {
    for (int k = 0; k < level.paths.length; k++) {
      if (isFree(k)) yield k;
    }
  }

  /// True only for a new hint. Host charges one hint on true.
  bool requestHint() {
    if (cleared || _hint != null) return false;
    _hint = moves.firstOrNull;
    if (_hint == null) return false;
    notifyListeners();
    return true;
  }

  void _remove(int k) {
    for (final cell in level.paths[k]) {
      _owner[cell] = -1;
    }
    _history.add(k);
    if (_hint == k) _hint = null;
  }

  RapidMove tryArrow(int k) {
    if (!active(k)) return RapidMove.ignored;
    if (firstBlocker(k) != null) return RapidMove.blocked;
    _remove(k);
    final result = cleared ? RapidMove.cleared : RapidMove.removed;
    notifyListeners();
    return result;
  }
}
