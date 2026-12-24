import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/game_providers.dart';

/// Plays sound effects via `audioplayers` and triggers haptics according
/// to the user's Settings.
class FeedbackService {
  FeedbackService(this._ref);

  final Ref _ref;
  AudioPlayer? _player;

  AudioPlayer _getPlayer() {
    return _player ??= AudioPlayer();
  }

  Future<void> onValidTap() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      await HapticFeedback.lightImpact();
    }
    if (settings.soundEnabled) {
      await _playAsset('sounds/exit.wav');
    }
  }

  Future<void> onBlockedTap() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      await HapticFeedback.heavyImpact();
    }
    if (settings.soundEnabled) {
      await _playAsset('sounds/blocked.wav');
    }
  }

  Future<void> onBoardComplete() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      await HapticFeedback.mediumImpact();
    }
    if (settings.soundEnabled) {
      await _playAsset('sounds/complete.wav');
    }
  }

  Future<void> _playAsset(String assetPath) async {
    try {
      final player = _getPlayer();
      await player.stop();
      await player.play(AssetSource(assetPath));
    } catch (_) {
      // Ignore audio errors in headless/test environments without platform plugins.
    }
  }

  void dispose() {
    _player?.dispose();
  }
}

final feedbackProvider = Provider<FeedbackService>((ref) {
  final service = FeedbackService(ref);
  ref.onDispose(service.dispose);
  return service;
});
