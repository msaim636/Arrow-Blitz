import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/game_providers.dart';

/// Plays sound effects via `audioplayers` and triggers haptics according
/// to the user's Settings.
class FeedbackService {
  FeedbackService(this._ref);

  static const int _poolSize = 3;

  final Ref _ref;
  final List<AudioPlayer> _players = [];
  int _nextPlayerIndex = 0;

  AudioPlayer _nextPlayer() {
    if (_players.length < _poolSize) {
      final player = AudioPlayer()..setPlayerMode(PlayerMode.lowLatency);
      _players.add(player);
      return player;
    }
    final player = _players[_nextPlayerIndex];
    _nextPlayerIndex = (_nextPlayerIndex + 1) % _poolSize;
    return player;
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
      final player = _nextPlayer();
      await player.stop();
      await player.play(AssetSource(assetPath));
    } catch (_) {
      // Ignore audio errors in headless/test environments without platform plugins.
    }
  }

  void dispose() {
    for (final player in _players) {
      player.dispose();
    }
    _players.clear();
  }
}

final feedbackProvider = Provider<FeedbackService>((ref) {
  final service = FeedbackService(ref);
  ref.onDispose(service.dispose);
  return service;
});
