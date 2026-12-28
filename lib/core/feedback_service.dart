import 'dart:async';

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart' show ShapeCue;
import 'package:arrowblitz_ui/arrowblitz_ui.dart' show arrowBlitzButtonTapSound;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sky_level_map/sky_level_map.dart' show skyLevelMapButtonTapSound;

import '../logic/game_providers.dart';

/// Plays instant, zero-latency overlapping sound effects via pre-loaded
/// [AudioPool]s (no `seek()` stalls or disk reloads on tap) and triggers
/// non-blocking haptics according to the user's Settings.
class FeedbackService {
  FeedbackService(this._ref) {
    arrowBlitzButtonTapSound = _handleGlobalButtonTap;
    skyLevelMapButtonTapSound = _handleGlobalButtonTap;
    unawaited(warmUp());
  }

  static const String _clickAsset = 'sounds/click.wav';
  static const String _exitAsset = 'sounds/exit.wav';
  static const String _blockedAsset = 'sounds/blocked.wav';
  static const String _completeAsset = 'sounds/complete.wav';

  final Ref _ref;
  final Map<String, AudioPool> _pools = {};
  final Map<ShapeCue, AudioPool> _shapePools = {};
  final AudioCache _shapeCache =
      AudioCache(prefix: 'packages/arrowblitz_shapes/assets/sfx/');
  bool _audioSupported = true;
  bool _warming = false;

  void _handleGlobalButtonTap() {
    unawaited(onButtonTap());
  }

  /// Pre-creates and pre-loads an [AudioPool] for each game sound so taps
  /// trigger audio immediately without blocking the UI thread.
  Future<void> warmUp() async {
    if (!_audioSupported || _warming) return;
    _warming = true;
    await _ensurePool(_clickAsset, minPlayers: 2, maxPlayers: 4);
    await _ensurePool(_exitAsset, minPlayers: 2, maxPlayers: 5);
    await _ensurePool(_blockedAsset, minPlayers: 1, maxPlayers: 3);
    await _ensurePool(_completeAsset, minPlayers: 1, maxPlayers: 2);
    for (final cue in ShapeCue.values) {
      await _ensureShapePool(cue);
    }
    _warming = false;
  }

  Future<AudioPool?> _ensureShapePool(ShapeCue cue) async {
    if (!_audioSupported) return null;
    final existing = _shapePools[cue];
    if (existing != null) return existing;

    final completer = Completer<AudioPool?>();
    runZonedGuarded(
      () async {
        try {
          final pool = await AudioPool.create(
            source: AssetSource('${cue.name}.wav'),
            audioCache: _shapeCache,
            minPlayers: 1,
            maxPlayers: cue == ShapeCue.slide ? 3 : 1,
          );
          if (_audioSupported) {
            _shapePools[cue] = pool;
            if (!completer.isCompleted) completer.complete(pool);
          } else {
            await pool.dispose();
            if (!completer.isCompleted) completer.complete(null);
          }
        } catch (error) {
          if (error is MissingPluginException) {
            _audioSupported = false;
          }
          if (!completer.isCompleted) completer.complete(null);
        }
      },
      (error, _) {
        if (error is MissingPluginException) {
          _audioSupported = false;
        }
        if (!completer.isCompleted) completer.complete(null);
      },
    );
    return completer.future;
  }

  /// Dispatches one of the four supplied Levels cues (`entry`, `slide`,
  /// `impact`, `clear`) respecting Sound and Vibration settings independently.
  void playShapeCue(ShapeCue cue) {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      switch (cue) {
        case ShapeCue.entry:
          break;
        case ShapeCue.slide:
          unawaited(HapticFeedback.lightImpact());
          break;
        case ShapeCue.impact:
          unawaited(HapticFeedback.mediumImpact());
          break;
        case ShapeCue.clear:
          unawaited(HapticFeedback.mediumImpact());
          break;
      }
    }
    if (settings.soundEnabled) {
      unawaited(_playShape(cue));
    }
  }

  Future<void> _playShape(ShapeCue cue) async {
    if (!_audioSupported) return;
    final pool = _shapePools[cue] ?? await _ensureShapePool(cue);
    if (pool == null || !_audioSupported) return;
    try {
      await pool.start(volume: 0.82);
    } on MissingPluginException {
      _audioSupported = false;
    } catch (_) {
      // Ignore audio errors in headless/test environments.
    }
  }

  Future<AudioPool?> _ensurePool(
    String assetPath, {
    int minPlayers = 1,
    int maxPlayers = 3,
  }) async {
    if (!_audioSupported) return null;
    final existing = _pools[assetPath];
    if (existing != null) return existing;

    final completer = Completer<AudioPool?>();
    runZonedGuarded(
      () async {
        try {
          final pool = await AudioPool.createFromAsset(
            path: assetPath,
            minPlayers: minPlayers,
            maxPlayers: maxPlayers,
          );
          if (_audioSupported) {
            _pools[assetPath] = pool;
            if (!completer.isCompleted) completer.complete(pool);
          } else {
            await pool.dispose();
            if (!completer.isCompleted) completer.complete(null);
          }
        } catch (error) {
          if (error is MissingPluginException) {
            _audioSupported = false;
          }
          if (!completer.isCompleted) completer.complete(null);
        }
      },
      (error, _) {
        if (error is MissingPluginException) {
          _audioSupported = false;
        }
        if (!completer.isCompleted) completer.complete(null);
      },
    );
    return completer.future;
  }

  Future<void> onButtonTap() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      unawaited(HapticFeedback.selectionClick());
    }
    if (settings.soundEnabled) {
      unawaited(_play(_clickAsset));
    }
  }

  Future<void> onValidTap() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      unawaited(HapticFeedback.lightImpact());
    }
    if (settings.soundEnabled) {
      unawaited(_play(_exitAsset));
    }
  }

  Future<void> onBlockedTap() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      unawaited(HapticFeedback.mediumImpact());
    }
    if (settings.soundEnabled) {
      unawaited(_play(_blockedAsset));
    }
  }

  Future<void> onBoardComplete() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      unawaited(HapticFeedback.mediumImpact());
    }
    if (settings.soundEnabled) {
      unawaited(_play(_completeAsset));
    }
  }

  Future<void> _play(String assetPath) async {
    if (!_audioSupported) return;
    final pool = _pools[assetPath] ?? await _ensurePool(assetPath);
    if (pool == null || !_audioSupported) return;
    try {
      await pool.start();
    } on MissingPluginException {
      _audioSupported = false;
    } catch (_) {
      // Ignore audio errors in headless/test environments.
    }
  }

  void dispose() {
    if (identical(arrowBlitzButtonTapSound, _handleGlobalButtonTap)) {
      arrowBlitzButtonTapSound = null;
    }
    if (identical(skyLevelMapButtonTapSound, _handleGlobalButtonTap)) {
      skyLevelMapButtonTapSound = null;
    }
    for (final pool in _pools.values) {
      unawaited(pool.dispose());
    }
    _pools.clear();
    for (final pool in _shapePools.values) {
      unawaited(pool.dispose());
    }
    _shapePools.clear();
  }
}

final feedbackProvider = Provider<FeedbackService>((ref) {
  final service = FeedbackService(ref);
  ref.onDispose(service.dispose);
  return service;
});
