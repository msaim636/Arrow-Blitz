import 'dart:async';

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart' show ShapeCue;
import 'package:arrowblitz_ui/arrowblitz_ui.dart' show arrowBlitzButtonTapSound;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sky_level_map/sky_level_map.dart'
    show skyLevelMapButtonTapSound;

import '../logic/game_providers.dart';

/// Fixed-size round-robin ring of preloaded [PlayerMode.lowLatency] players.
///
/// Unlike `AudioPool` (which skips `onPlayerComplete` in `lowLatency` mode and
/// leaks players forever during fast play), this ring allocates a fixed number
/// of players up front and stops each slot before calling `resume()`, forcing
/// Android `SoundPool` to replay cleanly from millisecond 0 on every tap.
class _LowLatencyRing {
  _LowLatencyRing(this._players);

  final List<AudioPlayer> _players;
  int _next = 0;
  bool _disposed = false;

  void play(double volume) {
    if (_disposed || _players.isEmpty) return;
    final player = _players[_next];
    _next = (_next + 1) % _players.length;
    unawaited(_fire(player, volume));
  }

  Future<void> _fire(AudioPlayer player, double volume) async {
    try {
      // On Android SoundPoolPlayer, stop() clears streamId so resume() calls
      // soundPool.play() from the beginning instead of resuming a dead stream.
      await player.stop();
      await player.setVolume(volume);
      await player.resume();
    } catch (_) {
      // Ignore transient audio errors or headless test environments.
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    final list = List<AudioPlayer>.of(_players);
    _players.clear();
    for (final p in list) {
      try {
        await p.dispose();
      } catch (_) {}
    }
  }
}

/// Zero-leak low-latency sound service. Taps never wait for audio or haptics.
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
  final Map<Object, Future<_LowLatencyRing?>> _inFlight = {};
  final Map<String, _LowLatencyRing> _rings = {};
  final Map<ShapeCue, _LowLatencyRing> _shapeRings = {};
  final AudioCache _shapeCache = AudioCache(
    prefix: 'packages/arrowblitz_shapes/assets/sfx/',
  );
  bool _audioSupported = true;
  Future<void>? _warmUpFuture;

  void _handleGlobalButtonTap() {
    onButtonTap();
  }

  /// Pre-loads fixed round-robin [SoundPool] rings for every sound in parallel
  /// so fast consecutive taps trigger audio immediately without leaking players.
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
        _ensureRing(_clickAsset, size: 3),
        _ensureRing(_exitAsset, size: 4),
        _ensureRing(_blockedAsset, size: 2),
        _ensureRing(_completeAsset, size: 1),
        for (final cue in ShapeCue.values) _ensureShapeRing(cue),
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

  Future<AudioPlayer?> _createPlayer(
    Source source, {
    AudioCache? cache,
  }) async {
    if (!_audioSupported) return null;
    final player = AudioPlayer();
    if (cache != null) player.audioCache = cache;
    try {
      await player.setPlayerMode(PlayerMode.lowLatency);
      await player.setAudioContext(_gameAudioContext);
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setSource(source);
      return player;
    } on MissingPluginException {
      _audioSupported = false;
      try {
        await player.dispose();
      } catch (_) {}
      return null;
    } catch (_) {
      try {
        await player.dispose();
      } catch (_) {}
      return null;
    }
  }

  Future<_LowLatencyRing?> _buildRing(
    Source source, {
    required int size,
    AudioCache? cache,
  }) async {
    if (!_audioSupported) return null;
    final completer = Completer<_LowLatencyRing?>();
    runZonedGuarded(
      () async {
        final players = <AudioPlayer>[];
        for (var i = 0; i < size; i++) {
          final p = await _createPlayer(source, cache: cache);
          if (p == null) break;
          players.add(p);
        }
        if (!_audioSupported || players.isEmpty) {
          for (final p in players) {
            try {
              await p.dispose();
            } catch (_) {}
          }
          if (!completer.isCompleted) completer.complete(null);
          return;
        }
        if (!completer.isCompleted) {
          completer.complete(_LowLatencyRing(players));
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

  int _sizeForCue(ShapeCue cue) => switch (cue) {
    ShapeCue.slide => 6,
    ShapeCue.impact => 2,
    ShapeCue.entry => 1,
    ShapeCue.clear => 1,
  };

  Future<_LowLatencyRing?> _ensureShapeRing(ShapeCue cue) {
    final existing = _shapeRings[cue];
    if (existing != null) return Future.value(existing);
    return _inFlight.putIfAbsent(cue, () async {
      try {
        final ring = await _buildRing(
          AssetSource('${cue.name}.wav'),
          size: _sizeForCue(cue),
          cache: _shapeCache,
        );
        if (ring != null && _audioSupported) {
          _shapeRings[cue] = ring;
        } else {
          await ring?.dispose();
        }
        return ring;
      } finally {
        _inFlight.remove(cue);
      }
    });
  }

  Future<_LowLatencyRing?> _ensureRing(String assetPath, {int size = 3}) {
    final existing = _rings[assetPath];
    if (existing != null) return Future.value(existing);
    return _inFlight.putIfAbsent(assetPath, () async {
      try {
        final ring = await _buildRing(AssetSource(assetPath), size: size);
        if (ring != null && _audioSupported) {
          _rings[assetPath] = ring;
        } else {
          await ring?.dispose();
        }
        return ring;
      } finally {
        _inFlight.remove(assetPath);
      }
    });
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
    final ring = _shapeRings[cue];
    if (ring != null) {
      ring.play(0.85);
      return;
    }
    unawaited(
      _ensureShapeRing(cue).then((loaded) {
        if (loaded != null && _audioSupported) loaded.play(0.85);
      }),
    );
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
    final ring = _rings[assetPath];
    if (ring != null) {
      ring.play(1.0);
      return;
    }
    unawaited(
      _ensureRing(assetPath).then((loaded) {
        if (loaded != null && _audioSupported) loaded.play(1.0);
      }),
    );
  }

  void dispose() {
    _audioSupported = false;
    if (identical(arrowBlitzButtonTapSound, _buttonCallback)) {
      arrowBlitzButtonTapSound = null;
    }
    if (identical(skyLevelMapButtonTapSound, _buttonCallback)) {
      skyLevelMapButtonTapSound = null;
    }
    for (final ring in _rings.values) {
      unawaited(ring.dispose());
    }
    _rings.clear();
    for (final ring in _shapeRings.values) {
      unawaited(ring.dispose());
    }
    _shapeRings.clear();
  }
}

final feedbackProvider = Provider<FeedbackService>((ref) {
  final service = FeedbackService(ref);
  ref.onDispose(service.dispose);
  return service;
});
