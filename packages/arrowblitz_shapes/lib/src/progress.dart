part of '../arrowblitz_shapes.dart';

/// Pure one-based ID translation for a versioned Levels save. Never use for
/// Rapid. Write the new version and all translated keys in one transaction.
class ShapeSaveMap {
  final String sourceVersion;

  ShapeSaveMap(this.sourceVersion) {
    if (sourceVersion != ShapePack.previousVersion &&
        sourceVersion != ShapePack.earlier300 &&
        sourceVersion != ShapePack.version) {
      throw FormatException('Unknown Levels version $sourceVersion');
    }
  }

  bool get isPrevious => sourceVersion == ShapePack.previousVersion;
  int level(int sourceId) {
    final upper = isPrevious ? ShapePack.previousCount : ShapePack.count;
    RangeError.checkValueInInterval(sourceId, 1, upper, 'sourceId');
    return isPrevious ? sourceId + ShapePack.introCount : sourceId;
  }

  /// For real records. Never fabricate wins, stars or rewards for the intro.
  Set<int> ids(Iterable<int> source) => source.map(level).toSet();

  /// Copy into a fresh map to prevent e.g. old key 1 overwriting old key 51.
  Map<int, T> byLevel<T>(Map<int, T> source) =>
      {for (final pair in source.entries) level(pair.key): pair.value};

  /// Call only on a saved profile. A new profile uses host defaults at ID 1.
  /// The first 50 stay playable for returning players without fake clears.
  Set<int> unlocked(Iterable<int> source) => {
        if (isPrevious)
          for (int i = 1; i <= ShapePack.introCount; i++) i,
        ...ids(source),
      };

  /// Only for a genuine ShapeController snapshot in the declared source
  /// version. Extra host fields are copied. Outer level keys need mapping too.
  /// A corrupted or incompatible board cannot invalidate permanent progress.
  Map<String, dynamic>? snapshot(
      ShapePack pack, Map<String, dynamic> source) {
    final raw = source['level'];
    if (source['pack'] != sourceVersion || raw is! int) return null;
    if (raw < 1 ||
        raw > (isPrevious ? ShapePack.previousCount : ShapePack.count)) {
      return null;
    }
    // Only the first 50 layouts changed between the two 300-board editions.
    if (sourceVersion == ShapePack.earlier300 && raw <= ShapePack.introCount) {
      return null;
    }
    final target = level(raw);
    final board = ShapeController(pack.level(target));
    try {
      final candidate = <String, dynamic>{
        ...source,
        'pack': ShapePack.version,
        'level': target,
      };
      if (!board.restore(candidate)) return null;
      return {...candidate, ...board.snapshot()};
    } finally {
      board.dispose();
    }
  }
}
