import 'dart:async';

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart' show ShapeCue;
import 'package:arrowblitz_ui/arrowblitz_ui.dart' show arrowBlitzButtonTapSound;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sky_level_map/sky_level_map.dart'
    show skyLevelMapButtonTapSound;

import '../logic/game_providers.dart';

/// Reuse small sound pools. Taps do not wait for sound or haptics.
class FeedbackService {
  FeedbackService(this._ref) {
    arrowBlitzButtonTapSound = _buttonCallback;
    skyLevelMapButtonTapSound = _buttonCallback;
    unawaited(warmUp());
  }

  static const String _clickAsset = 'sounds/click.wav';
  static const String _exitAsset = 'sounds/exit.wav';
  static const String _blockedAsset = 'sounds/blocked.wav';
  static const String _completeAsset = 'sounds/complete.wav';

  static final AudioContext _gameAudioContext = AudioContext(
    android: const AudioContextAndroid(
      isSpeakerphoneOn: false,
      stayAwake: false,
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  final Ref _ref;
  late final void Function() _buttonCallback = _handleGlobalButtonTap;
  final Map<Object, Future<AudioPool?>> _inFlight = {};
  final Map<String, AudioPool> _pools = {};
  final Map<ShapeCue, AudioPool> _shapePools = {};
  final AudioCache _shapeCache = AudioCache(
    prefix: 'packages/arrowblitz_shapes/assets/sfx/',
  );
  bool _audioSupported = true;
  Future<void>? _warmUpFuture;

  void _handleGlobalButtonTap() {
    unawaited(onButtonTap());
  }

  /// Pre-creates and pre-loads an [AudioPool] for each game sound in parallel
  /// so taps trigger audio immediately without blocking the UI thread.
  Future<void> warmUp() {
    if (!_audioSupported || !_ref.read(settingsProvider).soundEnabled) {
      return Future.value();
    }
    return _warmUpFuture ??= _doWarmUp();
  }

  Future<void> _doWarmUp() async {
    try {
      await _configureGlobalContext();
      await Future.wait<Object?>([
        _ensurePool(_clickAsset, minPlayers: 2, maxPlayers: 4),
        _ensurePool(_exitAsset, minPlayers: 3, maxPlayers: 6),
        _ensurePool(_blockedAsset, minPlayers: 1, maxPlayers: 2),
        _ensurePool(_completeAsset, minPlayers: 1, maxPlayers: 2),
        for (final cue in ShapeCue.values) _ensureShapePool(cue),
      ]);
    } finally {
      _warmUpFuture = null;
    }
  }

  Future<void> _configureGlobalContext() async {
    if (!_audioSupported) return;
    try {
      await AudioPlayer.global.setAudioContext(_gameAudioContext);
    } on MissingPluginException {
      _audioSupported = false;
    } catch (_) {
      // Ignore in headless/test environments.
    }
  }

  Future<AudioPool?> _ensureShapePool(ShapeCue cue) => _inFlight.putIfAbsent(
    cue,
    () => _loadShapePool(cue).whenComplete(() {
      _inFlight.remove(cue);
    }),
  );

  Future<AudioPool?> _loadShapePool(ShapeCue cue) async {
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
            audioContext: _gameAudioContext,
            playerMode: PlayerMode.lowLatency,
            minPlayers: cue == ShapeCue.slide ? 4 : 1,
            maxPlayers: cue == ShapeCue.slide ? 6 : 2,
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
      _playShape(cue);
    }
  }

  void _playShape(ShapeCue cue) {
    if (!_audioSupported) return;
    final pool = _shapePools[cue];
    if (pool != null) {
      unawaited(_startPool(pool, volume: 0.85));
      return;
    }
    unawaited(_ensureAndPlayShape(cue));
  }

  Future<void> _ensureAndPlayShape(ShapeCue cue) async {
    final pool = await _ensureShapePool(cue);
    if (pool == null || !_audioSupported) return;
    await _startPool(pool, volume: 0.85);
  }

  Future<void> _startPool(AudioPool pool, {double volume = 1.0}) async {
    try {
      await pool.start(volume: volume);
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
  }) => _inFlight.putIfAbsent(
    assetPath,
    () => _loadPool(assetPath, minPlayers, maxPlayers).whenComplete(() {
      _inFlight.remove(assetPath);
    }),
  );

  Future<AudioPool?> _loadPool(
    String assetPath,
    int minPlayers,
    int maxPlayers,
  ) async {
    if (!_audioSupported) return null;
    final existing = _pools[assetPath];
    if (existing != null) return existing;

    final completer = Completer<AudioPool?>();
    runZonedGuarded(
      () async {
        try {
          final pool = await AudioPool.createFromAsset(
            path: assetPath,
            playerMode: PlayerMode.lowLatency,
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
      _play(_clickAsset);
    }
  }

  Future<void> onValidTap() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      unawaited(HapticFeedback.lightImpact());
    }
    if (settings.soundEnabled) {
      _play(_exitAsset);
    }
  }

  Future<void> onBlockedTap() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      unawaited(HapticFeedback.mediumImpact());
    }
    if (settings.soundEnabled) {
      _play(_blockedAsset);
    }
  }

  Future<void> onBoardComplete() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      unawaited(HapticFeedback.mediumImpact());
    }
    if (settings.soundEnabled) {
      _play(_completeAsset);
    }
  }

  void _play(String assetPath) {
    if (!_audioSupported) return;
    final pool = _pools[assetPath];
    if (pool != null) {
      unawaited(_startPool(pool));
      return;
    }
    unawaited(_ensureAndPlay(assetPath));
  }

  Future<void> _ensureAndPlay(String assetPath) async {
    final pool = await _ensurePool(assetPath);
    if (pool == null || !_audioSupported) return;
    await _startPool(pool);
  }

  void dispose() {
    _audioSupported = false;
    if (identical(arrowBlitzButtonTapSound, _buttonCallback)) {
      arrowBlitzButtonTapSound = null;
    }
    if (identical(skyLevelMapButtonTapSound, _buttonCallback)) {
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
