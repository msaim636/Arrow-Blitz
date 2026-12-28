import 'dart:async';

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Optional adapter for a game without a sound manager. A missing device or
/// plugin must never block play or delay a cue until a later move.
class LevelSounds {
  final _pools = <ShapeCue, AudioPool>{};
  final _cache = AudioCache(prefix: 'packages/arrowblitz_shapes/assets/sfx/');
  bool enabled = true;
  bool _disposed = false;
  Future<void>? _loading;

  Future<void> prepare() => _loading ??= _prepare();

  Future<void> _prepare() async {
    await Future.wait(ShapeCue.values.map((cue) async {
      try {
        final pool = await AudioPool.create(
          source: AssetSource('${cue.name}.wav'),
          audioCache: _cache,
          minPlayers: 1,
          maxPlayers: cue == ShapeCue.slide ? 3 : 1,
        );
        if (_disposed) {
          await pool.dispose();
        } else {
          _pools[cue] = pool;
        }
      } catch (e) {
        debugPrint('Could not preload ${cue.name} ($e)');
      }
    }));
  }

  void play(ShapeCue cue) {
    if (!enabled || _disposed) return;
    final pool = _pools[cue];
    if (pool != null) unawaited(_play(pool));
  }

  Future<void> _play(AudioPool pool) async {
    try {
      await pool.start(volume: .82);
    } catch (e) {
      debugPrint('Sound output unavailable ($e)');
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    final pending = _loading;
    if (pending != null) await pending;
    await Future.wait(_pools.values.map((pool) => pool.dispose()));
    _pools.clear();
  }
}
