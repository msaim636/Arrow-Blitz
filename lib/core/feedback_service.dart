import 'dart:async';

import 'package:arrowblitz_ui/arrowblitz_ui.dart' show arrowBlitzButtonTapSound;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sky_level_map/sky_level_map.dart' show skyLevelMapButtonTapSound;

import '../logic/game_providers.dart';

class _SoundChannel {
  _SoundChannel(this.assetPath, this.size);

  final String assetPath;
  final int size;
  final List<AudioPlayer> players = [];
  int nextIndex = 0;
  bool warming = false;
  bool ready = false;
}

/// Plays zero-latency pre-warmed sound effects via `audioplayers` and triggers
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
  final Map<String, _SoundChannel> _channels = {
    _clickAsset: _SoundChannel(_clickAsset, 2),
    _exitAsset: _SoundChannel(_exitAsset, 3),
    _blockedAsset: _SoundChannel(_blockedAsset, 2),
    _completeAsset: _SoundChannel(_completeAsset, 1),
  };
  bool _audioSupported = true;

  void _handleGlobalButtonTap() {
    unawaited(onButtonTap());
  }

  /// Pre-creates and pre-loads every sound source once so taps play instantly
  /// without decoding or disk latency.
  Future<void> warmUp() async {
    if (!_audioSupported) return;
    for (final channel in _channels.values) {
      if (channel.ready || channel.warming || !_audioSupported) continue;
      channel.warming = true;
      await _warmChannel(channel);
      channel.warming = false;
    }
  }

  Future<void> _warmChannel(_SoundChannel channel) async {
    for (var i = 0; i < channel.size; i++) {
      if (!_audioSupported) return;
      AudioPlayer? player;
      runZonedGuarded(
        () {
          player = AudioPlayer()..setPlayerMode(PlayerMode.lowLatency);
        },
        (error, _) {
          if (error is MissingPluginException) {
            _audioSupported = false;
          }
        },
      );
      if (player == null || !_audioSupported) return;
      try {
        await player!.setReleaseMode(ReleaseMode.stop);
        await player!.setSource(AssetSource(channel.assetPath));
        channel.players.add(player!);
      } on MissingPluginException {
        _audioSupported = false;
        return;
      } catch (_) {
        // Ignore audio preload errors in headless environments.
      }
    }
    channel.ready = channel.players.isNotEmpty;
  }

  Future<void> onButtonTap() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      unawaited(HapticFeedback.selectionClick());
    }
    if (settings.soundEnabled) {
      unawaited(_playPreloaded(_clickAsset));
    }
  }

  Future<void> onValidTap() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      unawaited(HapticFeedback.lightImpact());
    }
    if (settings.soundEnabled) {
      unawaited(_playPreloaded(_exitAsset));
    }
  }

  Future<void> onBlockedTap() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      unawaited(HapticFeedback.mediumImpact());
    }
    if (settings.soundEnabled) {
      unawaited(_playPreloaded(_blockedAsset));
    }
  }

  Future<void> onBoardComplete() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      unawaited(HapticFeedback.mediumImpact());
    }
    if (settings.soundEnabled) {
      unawaited(_playPreloaded(_completeAsset));
    }
  }

  Future<void> _playPreloaded(String assetPath) async {
    if (!_audioSupported) return;
    final channel = _channels[assetPath];
    if (channel == null) return;

    if (channel.players.isEmpty) {
      unawaited(_warmChannel(channel));
      return;
    }

    final player = channel.players[channel.nextIndex];
    channel.nextIndex = (channel.nextIndex + 1) % channel.players.length;
    try {
      await player.seek(Duration.zero);
      await player.resume();
    } on MissingPluginException {
      _audioSupported = false;
    } catch (_) {
      try {
        await player.play(AssetSource(assetPath));
      } catch (_) {
        // Ignore audio errors in headless/test environments.
      }
    }
  }

  void dispose() {
    if (identical(arrowBlitzButtonTapSound, _handleGlobalButtonTap)) {
      arrowBlitzButtonTapSound = null;
    }
    if (identical(skyLevelMapButtonTapSound, _handleGlobalButtonTap)) {
      skyLevelMapButtonTapSound = null;
    }
    for (final channel in _channels.values) {
      for (final player in channel.players) {
        player.dispose();
      }
      channel.players.clear();
      channel.ready = false;
    }
  }
}

final feedbackProvider = Provider<FeedbackService>((ref) {
  final service = FeedbackService(ref);
  ref.onDispose(service.dispose);
  return service;
});
