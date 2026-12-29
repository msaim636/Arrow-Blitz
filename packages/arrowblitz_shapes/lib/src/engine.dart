part of '../arrowblitz_shapes.dart';

class ShapePack {
  static const version = 'sky-shapes-5';
  static const previous300 = {'sky-shapes-4', 'sky-shapes-3', earlier300};
  static const earlier300 = 'sky-shapes-2';
  static const previousVersion = 'sky-shapes-1';
  static const introCount = 50;
  static const previousCount = 250;
  static const count = introCount + previousCount;
  static const asset = 'packages/arrowblitz_shapes/assets/levels.json';
  static Future<ShapePack>? _cache;
  static ShapePack? _ready;

  /// The screen preloads this before exposing the live board to input.
  static ShapePack get loaded =>
      _ready ?? (throw StateError('Await ShapePack.load() before reading a board.'));

  static Future<ShapePack> load() => _cache ??= _readAsset();

  static Future<ShapePack> _readAsset() async {
    try {
      final data = await rootBundle.loadString(asset);
      final pack = await compute(
        ShapePack.decode, data, debugLabel: 'Levels decode',
      );
      _ready = pack;
      return pack;
    } catch (_) {
      _cache = null;
      rethrow;
    }
  }

  final List<ShapeLevel> levels;
  ShapePack._(this.levels);

  static ShapePack decode(String text) {
    final root = jsonDecode(text) as Map<String, dynamic>;
    if (root['schema'] != 1 || root['pack'] != version) {
      throw const FormatException('Unsupported shape pack');
    }
    final data = root['levels'] as List;
    final result = List<ShapeLevel>.generate(data.length, (i) {
      final level = ShapeLevel._(data[i] as Map<String, dynamic>);
      if (level.id != i + 1 ||
          level.mask.length != level.w * level.h ||
          level.guide.length != level.paths.length ||
          level.guide.toSet().length != level.paths.length ||
          level.guide.any((k) => k < 0 || k >= level.paths.length) ||
          level.w < 2 ||
          level.h < 2) {
        throw FormatException('Invalid shape at index $i');
      }
      return level;
    });
    if (result.length != count) {
      throw const FormatException('Expected 300 levels');
    }
    return ShapePack._(List.unmodifiable(result));
  }

  ShapeLevel level(int id) {
    RangeError.checkValueInInterval(id, 1, levels.length, 'level');
    return levels[id - 1];
  }
}

class ShapeLevel {
  final int id, w, h;
  final String name, kind, mask;

  final List<int> guide;

  /// Only the first three campaign boards have an introductory inset.
  /// Generated rounds, including Rapid, keep their original fit.
  double get boardScale {
    if (guide.isEmpty) return 1;
    return switch (id) {
      1 => .54,
      2 => .65,
      3 => .82,
      _ => 1.0,
    };
  }

  static String difficultyFor(int id) {
    if (id <= 7) return 'Easy';
    if (id <= 50) return 'Easy+';
    if (id <= 100) return 'Intermediate';
    if (id <= 150) return 'Challenging';
    if (id <= 200) return 'Hard';
    if (id <= 250) return 'Expert';
    if (id <= 280) return 'Master';
    return 'Extreme';
  }

  String get difficulty => difficultyFor(id);

  /// Only for translating unlock IDs from the original 250-level campaign.
  int? get previousId =>
      id > ShapePack.introCount ? id - ShapePack.introCount : null;

  /// Each path follows unit steps from tail to head. Cell ID = y * w + x.
  final List<List<int>> paths;
  ShapeLevel._(Map<String, dynamic> m)
      : id = m['id'],
        w = m['w'],
        h = m['h'],
        name = m['name'],
        kind = m['kind'],
        mask = m['mask'],
        guide = List<int>.unmodifiable(m['guide'] as List),
        paths = List<List<int>>.unmodifiable((m['arrows'] as List)
            .map((a) => List<int>.unmodifiable(a as List)));

  /// Constructs a [ShapeLevel] directly from an in-memory rectangular board
  /// (used by Rapid Fire so it shares the exact same motion, collision, and
  /// sound pipeline without modifying `levels.json`).
  ShapeLevel.fromBoard({
    required this.id,
    required this.w,
    required this.h,
    required List<List<int>> paths,
    this.name = 'Rapid',
    this.kind = 'rapid',
    String? mask,
  })  : guide = const <int>[],
        mask = mask ?? ('1' * (w * h)),
        paths = List<List<int>>.unmodifiable(
          paths.map((a) => List<int>.unmodifiable(a)),
        );

  int tone(int p) => mask.codeUnitAt(p) - 48;
}

enum ShapeMove { ignored, blocked, removed, cleared }

class ShapeController extends ChangeNotifier {
  final ShapeLevel level;
  late final List<int> _owner = List<int>.filled(level.w * level.h, -1);
  final List<int> _history = [];
  final Set<int> _red = <int>{};
  bool _restored = false;
  bool get restored => _restored;
  bool isRed(int k) => _red.contains(k);
  bool get hasRed => _red.isNotEmpty;
  int? get firstFreeRed => _red.where(isFree).firstOrNull;
  int? _hint;
  int _round = 0;
  int get round => _round;
  int? get hint => _hint;
  int get remaining => level.paths.length - _history.length;
  bool get cleared => remaining == 0;
  ShapeController(this.level) {
    _start();
  }

  void _start() {
    _round++;
    _hint = null;
    _history.clear();
    _restored = false;
    _red.clear();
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
  int? firstBlocker(int k) => contact(k)?.owner;

  ShapeContact? contact(int k) {
    if (!active(k)) return null;
    final a = level.paths[k], w = level.w, h = level.h;
    if (a.length < 2) return null;
    final d = a.last - a[a.length - 2];
    final dx = d.abs() == 1 ? d : 0, dy = d ~/ w;
    var x = a.last % w + dx, y = a.last ~/ w + dy;
    int steps = 1;
    while (x >= 0 && x < w && y >= 0 && y < h) {
      final id = _owner[x + w * y];
      if (id != -1) {
        final path = level.paths[id];
        final cell = x + w * y;
        final last = path.last == cell;
        final otherDir = path.last - path[path.length - 2];
        // Tip extension includes the rounded outline. Account for a
        // transverse arrowhead as well as a plain shaft at the hit cell.
        final radius = !last ? .1185 : otherDir == -d ? .381
            : otherDir == d ? .269 : .203;
        return ShapeContact(id, cell, steps, steps - .381 - radius);
      }
      steps++;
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
    // A player can follow any legal order. A cleared prefix is skipped.
    _hint = level.guide.where(isFree).firstOrNull ?? moves.firstOrNull;
    if (_hint == null) return false;
    notifyListeners();
    return true;
  }

  void _remove(int k) {
    for (final cell in level.paths[k]) {
      _owner[cell] = -1;
    }
    _history.add(k);
    _red.remove(k);
    if (_hint == k) _hint = null;
  }

  ShapeMove tryArrow(int k) {
    if (!active(k)) return ShapeMove.ignored;
    if (firstBlocker(k) != null) {
      if (_red.add(k)) notifyListeners();
      return ShapeMove.blocked;
    }
    _remove(k);
    final result = cleared ? ShapeMove.cleared : ShapeMove.removed;
    notifyListeners();
    return result;
  }

  /// Store this separately from the user's existing unlocks and scores.
  Map<String, dynamic> snapshot() => {
        'pack': ShapePack.version,
        'level': level.id,
        'removed': List<int>.of(_history),
        'red': _red.toList()
      };

  /// Validate against a fresh board to avoid replacing state on bad input.
  bool restore(Map<String, dynamic> snapshot) {
    final ids = snapshot['removed'];
    if (snapshot['pack'] != ShapePack.version ||
        snapshot['level'] != level.id ||
        ids is! List ||
        ids.length > level.paths.length) {
      return false;
    }
    final check = ShapeController(level);
    try {
      for (final k in ids) {
        if (k is! int || !check.isFree(k)) return false;
        check._remove(k);
      }
      final marks = snapshot['red'] ?? const <int>[];
      if (marks is! List || marks.length > check.remaining) return false;
      for (final k in marks) {
        if (k is! int || !check.active(k) || !check._red.add(k)) return false;
      }
      _start();
      _restored = true;
      _red.addAll(check._red);
      for (final k in check._history) {
        _remove(k);
      }
      notifyListeners();
      return true;
    } finally {
      check.dispose();
    }
  }
}
