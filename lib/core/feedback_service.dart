import 'dart:async';

import 'package:arrowblitz_ui/arrowblitz_ui.dart' show arrowBlitzButtonTapSound;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sky_level_map/sky_level_map.dart' show skyLevelMapButtonTapSound;

import '../logic/game_providers.dart';

/// Plays sound effects via `audioplayers` and triggers haptics according
/// to the user's Settings.
class FeedbackService {
  FeedbackService(this._ref) {
    arrowBlitzButtonTapSound = _handleGlobalButtonTap;
    skyLevelMapButtonTapSound = _handleGlobalButtonTap;
  }

  static const int _poolSize = 4;

  final Ref _ref;
  final List<AudioPlayer> _players = [];
  int _nextPlayerIndex = 0;
  bool _audioSupported = true;

  void _handleGlobalButtonTap() {
    onButtonTap();
  }

  AudioPlayer? _nextPlayer() {
    if (!_audioSupported) return null;
    if (_players.length < _poolSize) {
      AudioPlayer? created;
      runZonedGuarded(
        () {
          created = AudioPlayer()..setPlayerMode(PlayerMode.lowLatency);
        },
        (error, _) {
          if (error is MissingPluginException) {
            _audioSupported = false;
          }
        },
      );
      if (created != null && _audioSupported) {
        _players.add(created!);
        return created;
      }
      return null;
    }
    final player = _players[_nextPlayerIndex];
    _nextPlayerIndex = (_nextPlayerIndex + 1) % _poolSize;
    return player;
  }

  Future<void> onButtonTap() async {
    final settings = _ref.read(settingsProvider);
    if (settings.vibrationEnabled) {
      await HapticFeedback.selectionClick();
    }
    if (settings.soundEnabled) {
      await _playAsset('sounds/click.wav');
    }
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
    if (!_audioSupported) return;
    final player = _nextPlayer();
    if (player == null) return;
    try {
      await player.stop();
      await player.play(AssetSource(assetPath));
    } on MissingPluginException {
      _audioSupported = false;
    } catch (_) {
      // Ignore audio errors in headless/test environments without platform plugins.
    }
  }

  void dispose() {
    if (identical(arrowBlitzButtonTapSound, _handleGlobalButtonTap)) {
      arrowBlitzButtonTapSound = null;
    }
    if (identical(skyLevelMapButtonTapSound, _handleGlobalButtonTap)) {
      skyLevelMapButtonTapSound = null;
    }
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
