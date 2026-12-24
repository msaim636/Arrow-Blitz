import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/arrow.dart';
import '../models/game_state.dart';
import 'generator.dart';
import 'icon_mask_sampler.dart';
import 'path_check.dart';
import 'patterns.dart';

class StorageKeys {
  StorageKeys._();

  static const String unlockedLevel = 'unlocked_level';
  static const String rapidBestScore = 'rapid_best_score';
  static const String tutorialCompleted = 'tutorial_completed';
  static const String soundEnabled = 'sound_enabled';
  static const String vibrationEnabled = 'vibration_enabled';
  static const String darkMode = 'dark_mode';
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
      LevelGenerator.totalLevels,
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

  int _requestToken = 0;
  Timer? _autoExitTimer;

  @override
  GameState build() {
    ref.onDispose(() {
      _autoExitTimer?.cancel();
    });
    final unlocked = ref.read(progressProvider).unlockedLevel;
    return _createSyncLevelState(unlocked);
  }

  GameState _createSyncLevelState(int levelNumber) {
    final safeLevel = levelNumber.clamp(1, LevelGenerator.totalLevels);
    final spec = mixedPatternForLevel(safeLevel);
    final level = LevelGenerator.generateForLevel(safeLevel);
    return GameState(
      mode: GameMode.levels,
      lives: maxLives,
      timeSeconds: 0,
      boardCount: 0,
      levelNumber: safeLevel,
      difficulty: spec.difficulty,
      hintsRemaining: initialHints,
      showGridLines: false,
      level: level,
      initialLevel: level,
    );
  }

  /// Starts [levelNumber], sampling its icon mask asynchronously.
  void startLevel(int levelNumber) {
    _autoExitTimer?.cancel();
    final safeLevel = levelNumber.clamp(1, LevelGenerator.totalLevels);
    final spec = mixedPatternForLevel(safeLevel);
    final token = ++_requestToken;

    state = _createSyncLevelState(safeLevel);

    unawaited(_loadPatternLevel(safeLevel, spec, token));
  }

  Future<void> _loadPatternLevel(
    int levelNumber,
    PatternSpec spec,
    int token,
  ) async {
    final mask = await IconMaskSampler.samplePattern(spec);
    if (!ref.mounted || token != _requestToken) return;

    final generated = LevelGenerator.generateForPattern(
      levelNumber: levelNumber,
      gridSize: mask.gridSize,
      rows: mask.rows,
      mask: mask.cells,
    );

    state = state.copyWith(
      level: generated,
      initialLevel: generated,
      difficulty: spec.difficulty,
      isLoading: false,
      clearHighlight: true,
    );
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

  void toggleGridLines() {
    state = state.copyWith(showGridLines: !state.showGridLines);
  }
}

final levelsProvider = NotifierProvider<LevelsController, GameState>(
  LevelsController.new,
);

class RapidController extends Notifier<GameState> {
  static const int initialSeconds = 60;
  static const int wrongTapPenaltySeconds = 5;
  static const int bonusExitSeconds = 10;

  static final List<PatternSpec> _rapidPatterns =
      kLevelPatterns.where((p) => p.columns <= 20).toList();

  Timer? _timer;
  Timer? _autoExitTimer;
  int _boardSeed = 1;
  int _requestToken = 0;

  @override
  GameState build() {
    ref.onDispose(() {
      _timer?.cancel();
      _autoExitTimer?.cancel();
    });
    return _createInitialState(seed: 1);
  }

  GameState _createInitialState({required int seed}) {
    final spec = _pickPattern(seed);
    final level = LevelGenerator.generate(
      rows: spec.columns,
      columns: spec.columns,
      seed: seed,
      minArrowLength: 2,
      maxArrowLength: 12,
      includeBonusArrows: true,
    );
    return GameState(
      mode: GameMode.rapid,
      lives: 0,
      timeSeconds: initialSeconds,
      boardCount: 0,
      levelNumber: seed,
      difficulty: spec.difficulty,
      level: level,
      initialLevel: level,
    );
  }

  PatternSpec _pickPattern(int seed) {
    final rng = math.Random(seed);
    return _rapidPatterns[rng.nextInt(_rapidPatterns.length)];
  }

  void startRapid({int? seed, bool startTimer = true}) {
    _timer?.cancel();
    _autoExitTimer?.cancel();
    _boardSeed = seed ?? DateTime.now().millisecondsSinceEpoch;
    final token = ++_requestToken;
    state = _createInitialState(seed: _boardSeed);
    if (startTimer) {
      _startTicker();
      unawaited(_loadRapidPattern(_boardSeed, token));
    }
  }

  Future<void> _loadRapidPattern(int seed, int token) async {
    final spec = _pickPattern(seed);
    final mask = await IconMaskSampler.samplePattern(spec);
    if (!ref.mounted || token != _requestToken) return;

    final cols = math.min(20, mask.gridSize);
    final clippedMask = cols == mask.gridSize
        ? mask.cells
        : mask.cells.where((c) => c.row < cols && c.col < cols).toSet();

    final level = LevelGenerator.generate(
      rows: cols,
      columns: cols,
      seed: seed,
      minArrowLength: 2,
      maxArrowLength: 12,
      includeBonusArrows: true,
      playableCells: clippedMask.isEmpty ? null : clippedMask,
    );

    if (level.arrows.isNotEmpty) {
      state = state.copyWith(level: level, initialLevel: level);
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
    final spec = _pickPattern(_boardSeed);
    final nextBoard = LevelGenerator.generate(
      rows: spec.columns,
      columns: spec.columns,
      seed: _boardSeed,
      minArrowLength: 2,
      maxArrowLength: 12,
      includeBonusArrows: true,
    );
    state = state.copyWith(
      timeSeconds: state.timeSeconds + addedTime,
      boardCount: nextBoardCount,
      level: nextBoard,
      initialLevel: nextBoard,
      levelNumber: _boardSeed,
      redArrowIds: const {},
    );
    final token = ++_requestToken;
    unawaited(_loadRapidPattern(_boardSeed, token));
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
