import 'dart:async';
import 'dart:math' as math;

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/arrow.dart';
import '../models/game_state.dart';
import 'generator.dart';
import 'path_check.dart';

class StorageKeys {
  StorageKeys._();

  static const String unlockedLevel = 'unlocked_level';
  static const String levelsPackVersion = 'levels_pack_version';
  static const String levelsResetToOne = 'levels_reset_to_one_v3';
  static const String levelsBackupUnlockedLevel =
      'levels_backup_sky_shapes_1/unlocked_level';
  static const String rapidBestScore = 'rapid_best_score';
  static const String tutorialCompleted = 'tutorial_completed';
  static const String soundEnabled = 'sound_enabled';
  static const String vibrationEnabled = 'vibration_enabled';
  static const String darkMode = 'dark_mode';
}

/// One-time migration to `sky-shapes-3` (300 levels with updated intro 1..50,
/// preserving 51..300 identically).
/// Also applies a one-time reset to Level 1 as requested so previously skewed
/// test progress (e.g. Level 16) starts cleanly at Level 1.
/// Never modifies Rapid Fire data or settings.
Future<void> migrateLevelsProgress(SharedPreferences prefs) async {
  if (!(prefs.getBool(StorageKeys.levelsResetToOne) ?? false)) {
    final oldUnlocked = prefs.getInt(StorageKeys.unlockedLevel);
    if (oldUnlocked != null && oldUnlocked > 1) {
      await prefs.setInt(StorageKeys.levelsBackupUnlockedLevel, oldUnlocked);
    }
    await prefs.setInt(StorageKeys.unlockedLevel, 1);
    await prefs.setString(StorageKeys.levelsPackVersion, ShapePack.version);
    await prefs.setBool(StorageKeys.levelsResetToOne, true);
    return;
  }

  final storedVersion = prefs.getString(StorageKeys.levelsPackVersion);
  if (storedVersion == ShapePack.version) return;

  if (storedVersion == ShapePack.earlier300) {
    await prefs.setString(StorageKeys.levelsPackVersion, ShapePack.version);
    return;
  }

  final oldUnlocked = prefs.getInt(StorageKeys.unlockedLevel);
  final hasOldSnapshots =
      prefs.getKeys().any((k) => k.startsWith('levels/sky-shapes-1/'));
  final hasV2Snapshots =
      prefs.getKeys().any((k) => k.startsWith('levels/sky-shapes-2/'));

  if (hasV2Snapshots) {
    await prefs.setString(StorageKeys.levelsPackVersion, ShapePack.version);
    return;
  }

  final hasRealV1History =
      storedVersion == ShapePack.previousVersion ||
      hasOldSnapshots ||
      (oldUnlocked != null && oldUnlocked > 1);

  if (!hasRealV1History) {
    await prefs.setString(StorageKeys.levelsPackVersion, ShapePack.version);
    return;
  }

  final map = ShapeSaveMap(ShapePack.previousVersion);
  if (oldUnlocked != null) {
    await prefs.setInt(StorageKeys.levelsBackupUnlockedLevel, oldUnlocked);
    if (oldUnlocked >= 1 && oldUnlocked <= ShapePack.previousCount) {
      await prefs.setInt(StorageKeys.unlockedLevel, map.level(oldUnlocked));
    }
  }
  await prefs.setString(StorageKeys.levelsPackVersion, ShapePack.version);
}

/// Overridden in `main.dart` and tests with an initialized [SharedPreferences].
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

class SettingsState {
  const SettingsState({
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.darkMode = false,
  });

  final bool soundEnabled;
  final bool vibrationEnabled;
  final bool darkMode;

  SettingsState copyWith({
    bool? soundEnabled,
    bool? vibrationEnabled,
    bool? darkMode,
  }) {
    return SettingsState(
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      darkMode: darkMode ?? this.darkMode,
    );
  }
}

class SettingsController extends Notifier<SettingsState> {
  @override
  SettingsState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return SettingsState(
      soundEnabled: prefs.getBool(StorageKeys.soundEnabled) ?? true,
      vibrationEnabled: prefs.getBool(StorageKeys.vibrationEnabled) ?? true,
      darkMode: prefs.getBool(StorageKeys.darkMode) ?? false,
    );
  }

  Future<void> toggleSound(bool value) async {
    state = state.copyWith(soundEnabled: value);
    await ref
        .read(sharedPreferencesProvider)
        .setBool(StorageKeys.soundEnabled, value);
  }

  Future<void> toggleVibration(bool value) async {
    state = state.copyWith(vibrationEnabled: value);
    await ref
        .read(sharedPreferencesProvider)
        .setBool(StorageKeys.vibrationEnabled, value);
  }

  Future<void> toggleDarkMode(bool value) async {
    state = state.copyWith(darkMode: value);
    await ref
        .read(sharedPreferencesProvider)
        .setBool(StorageKeys.darkMode, value);
  }
}

final settingsProvider = NotifierProvider<SettingsController, SettingsState>(
  SettingsController.new,
);

class ProgressState {
  const ProgressState({
    this.unlockedLevel = 1,
    this.rapidBestScore = 0,
    this.tutorialCompleted = false,
  });

  final int unlockedLevel;
  final int rapidBestScore;
  final bool tutorialCompleted;

  ProgressState copyWith({
    int? unlockedLevel,
    int? rapidBestScore,
    bool? tutorialCompleted,
  }) {
    return ProgressState(
      unlockedLevel: unlockedLevel ?? this.unlockedLevel,
      rapidBestScore: rapidBestScore ?? this.rapidBestScore,
      tutorialCompleted: tutorialCompleted ?? this.tutorialCompleted,
    );
  }
}

class ProgressController extends Notifier<ProgressState> {
  @override
  ProgressState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return ProgressState(
      unlockedLevel: prefs.getInt(StorageKeys.unlockedLevel) ?? 1,
      rapidBestScore: prefs.getInt(StorageKeys.rapidBestScore) ?? 0,
      tutorialCompleted: prefs.getBool(StorageKeys.tutorialCompleted) ?? false,
    );
  }

  Future<void> completeTutorial() async {
    if (!state.tutorialCompleted) {
      state = state.copyWith(tutorialCompleted: true);
      await ref
          .read(sharedPreferencesProvider)
          .setBool(StorageKeys.tutorialCompleted, true);
    }
  }

  Future<void> unlockNextLevel(int completedLevel) async {
    final next = math.min(
      ShapePack.count,
      completedLevel + 1,
    );
    if (next > state.unlockedLevel) {
      state = state.copyWith(unlockedLevel: next);
      await ref
          .read(sharedPreferencesProvider)
          .setInt(StorageKeys.unlockedLevel, next);
    }
  }

  Future<void> updateRapidBestScore(int score) async {
    if (score > state.rapidBestScore) {
      state = state.copyWith(rapidBestScore: score);
      await ref
          .read(sharedPreferencesProvider)
          .setInt(StorageKeys.rapidBestScore, score);
    }
  }
}

final progressProvider = NotifierProvider<ProgressController, ProgressState>(
  ProgressController.new,
);

class LevelsController extends Notifier<GameState> {
  static const int maxLives = 3;
  static const int initialHints = 3;

  Timer? _autoExitTimer;

  @override
  GameState build() {
    ref.onDispose(() {
      _autoExitTimer?.cancel();
    });
    final unlocked = ref.read(progressProvider).unlockedLevel;
    return _createSyncLevelState(unlocked);
  }

  static String _campaignDifficulty(int levelNumber) {
    if (levelNumber <= 20) return 'Easy';
    if (levelNumber <= 30) return 'Normal';
    if (levelNumber <= ShapePack.introCount) return 'Intermediate';
    return 'Expert';
  }

  GameState _createSyncLevelState(int levelNumber) {
    final safeLevel = levelNumber.clamp(1, ShapePack.count);
    final generatorLevel = safeLevel.clamp(1, LevelGenerator.totalLevels);
    final level = LevelGenerator.generateForLevel(generatorLevel);
    return GameState(
      mode: GameMode.levels,
      lives: maxLives,
      timeSeconds: 0,
      boardCount: 0,
      levelNumber: safeLevel,
      difficulty: _campaignDifficulty(safeLevel),
      hintsRemaining: initialHints,
      showGridLines: false,
      level: level,
      initialLevel: level,
    );
  }

  /// Starts [levelNumber] with a campaign puzzle (1..300).
  void startLevel(int levelNumber) {
    _autoExitTimer?.cancel();
    final safeLevel = levelNumber.clamp(1, ShapePack.count);
    state = _createSyncLevelState(safeLevel);
  }

  void handleArrowExit(Arrow arrow) {
    final remaining =
        state.level.arrows.where((a) => a.id != arrow.id).toList();
    final updatedRed = Set<String>.from(state.redArrowIds)..remove(arrow.id);

    state = state.copyWith(
      level: state.level.copyWith(arrows: remaining),
      redArrowIds: updatedRed,
      clearHighlight: state.highlightedArrowId == arrow.id,
    );

    if (remaining.isEmpty) {
      _autoExitTimer?.cancel();
      ref.read(progressProvider.notifier).unlockNextLevel(state.levelNumber);
      return;
    }

    if (updatedRed.isNotEmpty) {
      _scheduleAutoExit();
    }
  }

  void _scheduleAutoExit() {
    _autoExitTimer?.cancel();
    _autoExitTimer = Timer(const Duration(milliseconds: 340), () {
      if (!ref.mounted) return;
      stepAutoExit();
    });
  }

  /// Removes a single unblocked red arrow (if any) and schedules the next one
  /// sequentially so it never exits simultaneously with its obstacle.
  void stepAutoExit() {
    if (state.redArrowIds.isEmpty || state.level.arrows.isEmpty) return;

    final currentBoard = state.level;
    Arrow? unblockedRed;
    for (final candidate in currentBoard.arrows) {
      if (state.redArrowIds.contains(candidate.id) &&
          PathCheck.canExit(candidate, currentBoard)) {
        unblockedRed = candidate;
        break;
      }
    }

    if (unblockedRed == null) return;

    final remaining =
        currentBoard.arrows.where((a) => a.id != unblockedRed!.id).toList();
    final updatedRed = Set<String>.from(state.redArrowIds)
      ..remove(unblockedRed.id);

    state = state.copyWith(
      level: currentBoard.copyWith(arrows: remaining),
      redArrowIds: updatedRed,
      clearHighlight: state.highlightedArrowId == unblockedRed.id,
    );

    if (remaining.isEmpty) {
      _autoExitTimer?.cancel();
      ref.read(progressProvider.notifier).unlockNextLevel(state.levelNumber);
    } else if (updatedRed.isNotEmpty) {
      _scheduleAutoExit();
    }
  }

  void handleWrongTap([Arrow? blockedArrow]) {
    if (state.lives <= 0) return;
    final updatedRed = Set<String>.from(state.redArrowIds);
    if (blockedArrow != null) {
      updatedRed.add(blockedArrow.id);
    }
    state = state.copyWith(
      lives: state.lives - 1,
      redArrowIds: updatedRed,
    );
  }

  /// Highlights a currently solvable arrow and consumes 1 hint.
  void showHint() {
    if (state.hintsRemaining <= 0) return;
    for (final arrow in state.level.arrows) {
      if (PathCheck.canExit(arrow, state.level)) {
        state = state.copyWith(
          highlightedArrowId: arrow.id,
          hintsRemaining: state.hintsRemaining - 1,
        );
        return;
      }
    }
  }

  /// Consumes 1 hint after an external [ShapeBoard] hint was activated.
  void consumeHint() {
    if (state.hintsRemaining <= 0) return;
    state = state.copyWith(hintsRemaining: state.hintsRemaining - 1);
  }

  /// Grants [count] hint(s), e.g. after watching a rewarded ad.
  void addHint([int count = 1]) {
    if (count <= 0) return;
    state = state.copyWith(hintsRemaining: state.hintsRemaining + count);
  }

  /// Marks the active shape level as completed once and unlocks the next level.
  void completeShapeLevel(int levelNumber) {
    _autoExitTimer?.cancel();
    ref.read(progressProvider.notifier).unlockNextLevel(levelNumber);
  }

  void toggleGridLines() {
    state = state.copyWith(showGridLines: !state.showGridLines);
  }
}

final levelsProvider = NotifierProvider<LevelsController, GameState>(
  LevelsController.new,
);

class RapidController extends Notifier<GameState> {
  static const int initialSeconds = 60;
  static const int wrongTapPenaltySeconds = 10;
  static const int bonusExitSeconds = 10;

  Timer? _timer;
  Timer? _autoExitTimer;
  int _boardSeed = 1;

  @override
  GameState build() {
    ref.onDispose(() {
      _timer?.cancel();
      _autoExitTimer?.cancel();
    });
    return _createBoardState(seed: 1, boardCount: 0, timeSeconds: initialSeconds);
  }

  int _rapidColumnsForBoard(int boardCount) =>
      math.min(34, 18 + boardCount * 2);

  GameState _createBoardState({
    required int seed,
    required int boardCount,
    required int timeSeconds,
  }) {
    final cols = _rapidColumnsForBoard(boardCount);
    final rows = (cols * 1.45).round();
    final generated = LevelGenerator.generate(
      rows: rows,
      columns: cols,
      seed: seed,
      minArrowLength: 3,
      maxArrowLength: 16,
      includeBonusArrows: true,
      complexityLevel: 80 + boardCount * 25,
    );
    // Keep only arrows with >= 2 cells so ShapeBoard has unambiguous direction.
    final validArrows =
        generated.arrows.where((a) => a.cells.length >= 2).toList();
    final level = validArrows.length == generated.arrows.length
        ? generated
        : generated.copyWith(arrows: validArrows);
    return GameState(
      mode: GameMode.rapid,
      lives: 0,
      timeSeconds: timeSeconds,
      boardCount: boardCount,
      levelNumber: seed,
      difficulty: boardCount >= 2 ? 'Extreme' : 'Hard',
      level: level,
      initialLevel: level,
    );
  }

  void startRapid({int? seed, bool startTimer = true}) {
    _timer?.cancel();
    _autoExitTimer?.cancel();
    _boardSeed = seed ?? DateTime.now().millisecondsSinceEpoch;
    state = _createBoardState(
      seed: _boardSeed,
      boardCount: 0,
      timeSeconds: initialSeconds,
    );
    if (startTimer) {
      _startTicker();
    }
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      tick();
    });
  }

  void togglePause() {
    if (state.isGameOver) return;
    final nextPaused = !state.isPaused;
    state = state.copyWith(isPaused: nextPaused);
    if (nextPaused) {
      _timer?.cancel();
    } else {
      _startTicker();
    }
  }

  void stopTimer() {
    _timer?.cancel();
    _autoExitTimer?.cancel();
  }

  void tick() {
    if (state.isPaused || state.isGameOver) return;
    final nextTime = math.max(0, state.timeSeconds - 1);
    state = state.copyWith(timeSeconds: nextTime);
    if (nextTime == 0) {
      _finishGame();
    }
  }

  void handleArrowExit(Arrow arrow) {
    if (state.isPaused || state.isGameOver) return;

    final addedTime = arrow.isBonus ? bonusExitSeconds : 0;
    final remaining =
        state.level.arrows.where((a) => a.id != arrow.id).toList();
    final updatedRed = Set<String>.from(state.redArrowIds)..remove(arrow.id);

    if (remaining.isEmpty) {
      _autoExitTimer?.cancel();
      _advanceRapidBoard(addedTime);
    } else {
      state = state.copyWith(
        timeSeconds: state.timeSeconds + addedTime,
        level: state.level.copyWith(arrows: remaining),
        redArrowIds: updatedRed,
      );
      if (updatedRed.isNotEmpty) {
        _scheduleAutoExit();
      }
    }
  }

  void _advanceRapidBoard(int addedTime) {
    final nextBoardCount = state.boardCount + 1;
    _boardSeed += 1;
    ref.read(progressProvider.notifier).updateRapidBestScore(nextBoardCount);
    state = _createBoardState(
      seed: _boardSeed,
      boardCount: nextBoardCount,
      timeSeconds: state.timeSeconds + addedTime,
    );
  }

  void _scheduleAutoExit() {
    _autoExitTimer?.cancel();
    _autoExitTimer = Timer(const Duration(milliseconds: 340), () {
      if (!ref.mounted) return;
      stepAutoExit();
    });
  }

  void stepAutoExit() {
    if (state.isPaused ||
        state.isGameOver ||
        state.redArrowIds.isEmpty ||
        state.level.arrows.isEmpty) {
      return;
    }

    final currentBoard = state.level;
    Arrow? unblockedRed;
    for (final candidate in currentBoard.arrows) {
      if (state.redArrowIds.contains(candidate.id) &&
          PathCheck.canExit(candidate, currentBoard)) {
        unblockedRed = candidate;
        break;
      }
    }

    if (unblockedRed == null) return;

    final addedTime = unblockedRed.isBonus ? bonusExitSeconds : 0;
    final remaining =
        currentBoard.arrows.where((a) => a.id != unblockedRed!.id).toList();
    final updatedRed = Set<String>.from(state.redArrowIds)
      ..remove(unblockedRed.id);

    if (remaining.isEmpty) {
      _autoExitTimer?.cancel();
      _advanceRapidBoard(addedTime);
    } else {
      state = state.copyWith(
        timeSeconds: state.timeSeconds + addedTime,
        level: currentBoard.copyWith(arrows: remaining),
        redArrowIds: updatedRed,
      );
      if (updatedRed.isNotEmpty) {
        _scheduleAutoExit();
      }
    }
  }

  void handleWrongTap([Arrow? blockedArrow]) {
    if (state.isPaused || state.isGameOver) return;
    final nextTime = math.max(0, state.timeSeconds - wrongTapPenaltySeconds);
    final updatedRed = Set<String>.from(state.redArrowIds);
    if (blockedArrow != null) {
      updatedRed.add(blockedArrow.id);
    }
    state = state.copyWith(
      timeSeconds: nextTime,
      redArrowIds: updatedRed,
    );
    if (nextTime == 0) {
      _finishGame();
    }
  }

  void _finishGame() {
    _timer?.cancel();
    ref.read(progressProvider.notifier).updateRapidBestScore(state.boardCount);
  }
}

final rapidProvider = NotifierProvider<RapidController, GameState>(
  RapidController.new,
);
