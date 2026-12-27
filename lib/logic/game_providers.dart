import 'dart:async';
import 'dart:math' as math;

import 'package:arrowblitz_rapid/arrowblitz_rapid.dart' as rapid_pack;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../models/arrow.dart';
import '../models/game_state.dart';
import '../models/level.dart';
import 'generator.dart';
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

  /// Starts [levelNumber] with a full-grid puzzle.
  void startLevel(int levelNumber) {
    _autoExitTimer?.cancel();
    final safeLevel = levelNumber.clamp(1, LevelGenerator.totalLevels);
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
  static const int initialSeconds = 90;
  static const int wrongTapPenaltySeconds = 5;
  static const int bonusExitSeconds = 20;

  static rapid_pack.RapidPack? _cachedPack;
  static void setCachedPack(rapid_pack.RapidPack pack) => _cachedPack = pack;

  Timer? _timer;
  Timer? _autoExitTimer;
  int _boardSeed = 1;
  List<int> _shuffledIds = const [];
  int _shuffleIndex = 0;
  int _rapidToken = 0;

  @override
  GameState build() {
    ref.onDispose(() {
      _timer?.cancel();
      _autoExitTimer?.cancel();
    });
    return _createBoardState(seed: 1, boardCount: 0, timeSeconds: initialSeconds);
  }

  void _initShuffle(int seed) {
    final rng = math.Random(seed);
    final ids = List<int>.generate(LevelGenerator.totalLevels, (i) => i + 1)
      ..shuffle(rng);
    _shuffledIds = ids;
    _shuffleIndex = 0;
  }

  int _currentShuffledId() {
    if (_shuffledIds.isEmpty) return 1;
    return _shuffledIds[_shuffleIndex % _shuffledIds.length];
  }

  Level _levelFromRapidShape(rapid_pack.RapidLevel shape, int seed) {
    final rng = math.Random(seed ^ 0x5A5A);
    final total = shape.paths.length;
    final bonusCount = math.max(1, (total * 0.15).round());
    final bonusIndices = List<int>.generate(total, (i) => i)..shuffle(rng);
    final bonusSet = bonusIndices.take(bonusCount).toSet();

    final arrows = <Arrow>[];
    for (var i = 0; i < total; i++) {
      final path = shape.paths[i];
      final cells = [
        for (final p in path) GridCell(p ~/ shape.w, p % shape.w),
      ];
      final tail = cells[cells.length - 2];
      final head = cells.last;
      final dRow = head.row - tail.row;
      final dCol = head.col - tail.col;
      final dir = dCol == 1
          ? ArrowDirection.right
          : dCol == -1
              ? ArrowDirection.left
              : dRow == 1
                  ? ArrowDirection.down
                  : ArrowDirection.up;
      final isBonus = bonusSet.contains(i);
      arrows.add(
        Arrow(
          id: 'rapid_${shape.id}_$i',
          cells: cells,
          direction: dir,
          isBonus: isBonus,
          colorValue: isBonus
              ? AppColors.bonusArrowValues[
                  rng.nextInt(AppColors.bonusArrowValues.length)]
              : AppColors.arrowLineValue,
        ),
      );
    }

    final playable = <GridCell>{
      for (var p = 0; p < shape.mask.length; p++)
        if (shape.tone(p) > 0) GridCell(p ~/ shape.w, p % shape.w),
    };

    return Level(
      rows: shape.h,
      columns: shape.w,
      arrows: arrows,
      playableCells: playable,
    );
  }

  int _rapidColumnsForBoard(int boardCount) =>
      math.min(44, 20 + boardCount * 4);

  GameState _createBoardState({
    required int seed,
    required int boardCount,
    required int timeSeconds,
  }) {
    final pack = _cachedPack;
    final Level level;
    if (pack != null) {
      final shapeId = _currentShuffledId();
      level = _levelFromRapidShape(pack.level(shapeId), seed);
    } else {
      final cols = _rapidColumnsForBoard(boardCount);
      final rows = (cols * 1.5).round();
      level = LevelGenerator.generate(
        rows: rows,
        columns: cols,
        seed: seed,
        minArrowLength: 2,
        maxArrowLength: 14,
        includeBonusArrows: true,
        complexityLevel: 60 + boardCount * 20,
      );
    }
    return GameState(
      mode: GameMode.rapid,
      lives: 0,
      timeSeconds: timeSeconds,
      boardCount: boardCount,
      levelNumber: seed,
      difficulty: boardCount >= 3 ? 'Extreme' : 'Hard',
      level: level,
      initialLevel: level,
    );
  }

  void startRapid({int? seed, bool startTimer = true}) {
    _timer?.cancel();
    _autoExitTimer?.cancel();
    _boardSeed = seed ?? DateTime.now().millisecondsSinceEpoch;
    _initShuffle(_boardSeed);
    final token = ++_rapidToken;
    state = _createBoardState(
      seed: _boardSeed,
      boardCount: 0,
      timeSeconds: initialSeconds,
    );
    if (startTimer) {
      _startTicker();
      if (_cachedPack == null) {
        unawaited(_loadPackAndApply(token));
      }
    }
  }

  Future<void> _loadPackAndApply(int token) async {
    try {
      final pack = await rapid_pack.RapidPack.load();
      _cachedPack = pack;
      if (!ref.mounted || token != _rapidToken || state.isGameOver) return;
      final level =
          _levelFromRapidShape(pack.level(_currentShuffledId()), _boardSeed);
      state = state.copyWith(level: level, initialLevel: level);
    } catch (_) {
      // Keep procedural board if asset loading is unavailable.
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
    _shuffleIndex += 1;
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
