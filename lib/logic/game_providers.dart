import 'dart:async';
import 'dart:math' as math;

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter/foundation.dart' show compute, debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/arrow.dart';
import '../models/game_state.dart';
import '../models/level.dart';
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

/// Preserve previously unlocked levels instead of running the old test reset.
Future<void> migrateLevelsProgress(SharedPreferences prefs) async {
  if (!(prefs.getBool(StorageKeys.levelsResetToOne) ?? false)) {
    await prefs.setBool(StorageKeys.levelsResetToOne, true);
  }

  final storedVersion = prefs.getString(StorageKeys.levelsPackVersion);
  if (storedVersion == ShapePack.version) return;

  final oldUnlocked = prefs.getInt(StorageKeys.unlockedLevel);
  // A stale v1 snapshot must never shift a player's 300-level progress.
  // Only use untagged v1 history if no later campaign history exists.
  final versionlessV1 = storedVersion == null &&
      prefs.getKeys().any((k) => k.startsWith('levels/sky-shapes-1/')) &&
      !prefs.getKeys().any(
        (k) => RegExp(r'^levels/sky-shapes-[2-5]/').hasMatch(k),
      );
  if (storedVersion != ShapePack.previousVersion && !versionlessV1) {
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
    final next = math.min(ShapePack.count, completedLevel + 1);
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
    late final level = LevelGenerator.generateForLevel(generatorLevel);
    return GameState(
      mode: GameMode.levels,
      lives: maxLives,
      timeSeconds: 0,
      boardCount: 0,
      levelNumber: safeLevel,
      difficulty: _campaignDifficulty(safeLevel),
      hintsRemaining: initialHints,
      showGridLines: false,
      levelFactory: () => level,
    );
  }

  /// Starts [levelNumber] with a campaign puzzle (1..300).
  void startLevel(int levelNumber) {
    _autoExitTimer?.cancel();
    final safeLevel = levelNumber.clamp(1, ShapePack.count);
    state = _createSyncLevelState(safeLevel);
  }

  void handleArrowExit(Arrow arrow) {
    final remaining = state.level.arrows
        .where((a) => a.id != arrow.id)
        .toList();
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

    final remaining = currentBoard.arrows
        .where((a) => a.id != unblockedRed!.id)
        .toList();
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
    state = state.copyWith(lives: state.lives - 1, redArrowIds: updatedRed);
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

/// Keep providers, plugins and widgets outside the worker isolate.
Level _generateRapid(({int seed, int board}) request) {
  final cols = math.min(34, 18 + request.board * 2);
  final generated = LevelGenerator.generate(
    rows: (cols * 1.45).round(),
    columns: cols,
    seed: request.seed,
    minArrowLength: 3,
    maxArrowLength: 16,
    includeBonusArrows: true,
    complexityLevel: 80 + request.board * 25,
  );
  return generated.copyWith(
    arrows: generated.arrows.where((a) => a.cells.length >= 2).toList(),
  );
}

class RapidController extends Notifier<GameState> {
  static const int initialSeconds = 60;
  static const int wrongTapPenaltySeconds = 10;
  static const int bonusExitSeconds = 10;

  Timer? _timer;
  int _session = 0;
  bool _timed = false;
  Future<Level?>? _pending;
  Level? _prepared;

  static const _empty = Level(rows: 1, columns: 1, arrows: []);
  GameState _board({
    required int seed,
    required int boardCount,
    required int timeSeconds,
    Level? level,
    bool paused = false,
  }) => GameState(
    mode: GameMode.rapid,
    lives: 0,
    timeSeconds: timeSeconds,
    boardCount: boardCount,
    levelNumber: seed,
    difficulty: boardCount >= 2 ? 'Extreme' : 'Hard',
    level: level ?? _empty,
    initialLevel: level,
    isLoading: level == null,
    isPaused: paused,
  );

  @override
  GameState build() {
    ref.onDispose(stopTimer);
    // Avoid generating a throwaway board just before the first round.
    return _board(seed: 1, boardCount: 0, timeSeconds: initialSeconds);
  }

  void startRapid({int? seed, bool startTimer = true}) {
    stopTimer();
    _timed = startTimer;
    _openBoard(
      seed ?? DateTime.now().millisecondsSinceEpoch,
      0,
      initialSeconds,
    );
  }

  Future<Level?> _prepare(int seed, int board) async {
    try {
      // Web compute runs on the main thread. Allow a loading frame first.
      if (kIsWeb) await Future<void>.delayed(const Duration(milliseconds: 32));
      return await compute(_generateRapid, (
        seed: seed,
        board: board,
      ), debugLabel: 'Rapid board ${board + 1}');
    } catch (e) {
      debugPrint('Rapid board worker unavailable: $e');
      return null;
    }
  }

  void _openBoard(int seed, int number, int seconds) {
    final ready = _prepared;
    final pending = _pending;
    _pending = null;
    _prepared = null;
    // The untimed, manually stepped API remains synchronous.
    if (!_timed || ready != null) {
      _install(
        ready ?? _generateRapid((seed: seed, board: number)),
        seed,
        number,
        seconds,
        false,
      );
      return;
    }
    _timer?.cancel();
    state = _board(seed: seed, boardCount: number, timeSeconds: seconds);
    final ticket = _session;
    unawaited(
      (pending ?? _prepare(seed, number)).then((level) {
        if (!ref.mounted || ticket != _session || state.levelNumber != seed) {
          return;
        }
        _install(
          level ?? _generateRapid((seed: seed, board: number)),
          seed,
          number,
          seconds,
          state.isPaused,
        );
      }),
    );
  }

  void _install(Level level, int seed, int number, int seconds, bool paused) {
    state = _board(
      seed: seed,
      boardCount: number,
      timeSeconds: seconds,
      level: level,
      paused: paused,
    );
    if (!_timed) return;
    if (!paused && !(_timer?.isActive ?? false)) _startTicker();
    if (!kIsWeb) {
      final ticket = _session;
      final job = _prepare(seed + 1, number + 1);
      _pending = job;
      unawaited(
        job.then((next) {
          if (ticket == _session && identical(_pending, job)) _prepared = next;
        }),
      );
    }
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  void togglePause() {
    if (state.isGameOver) return;
    state = state.copyWith(isPaused: !state.isPaused);
    if (state.isPaused) {
      _timer?.cancel();
    } else if (_timed && !state.isLoading) {
      _startTicker();
    }
  }

  void stopTimer() {
    _session++;
    _timer?.cancel();
    _timer = null;
    _pending = null;
    _prepared = null;
    _timed = false;
  }

  bool get _locked => state.isPaused || state.isLoading || state.isGameOver;
  void tick() {
    if (_locked) return;
    final nextTime = math.max(0, state.timeSeconds - 1);
    state = state.copyWith(timeSeconds: nextTime);
    if (nextTime == 0) _finishGame();
  }

  void handleArrowExit(Arrow arrow) {
    if (_locked) return;
    final arrows = state.level.arrows;
    // IDs repeat between rounds. Reject duplicate and stale callbacks.
    final index = arrows.indexOf(arrow);
    if (index < 0) return;
    final seconds = state.timeSeconds + (arrow.isBonus ? bonusExitSeconds : 0);
    if (arrows.length == 1) {
      final count = state.boardCount + 1;
      ref.read(progressProvider.notifier).updateRapidBestScore(count);
      _openBoard(state.levelNumber + 1, count, seconds);
      return;
    }
    final remaining = List<Arrow>.of(arrows)..removeAt(index);
    state = state.copyWith(
      timeSeconds: seconds,
      level: state.level.copyWith(arrows: remaining),
      redArrowIds: state.redArrowIds.contains(arrow.id)
          ? (Set<String>.of(state.redArrowIds)..remove(arrow.id))
          : state.redArrowIds,
    );
  }

  void handleWrongTap([Arrow? blockedArrow]) {
    if (_locked) return;
    if (blockedArrow != null && !state.level.arrows.contains(blockedArrow)) {
      return;
    }
    final nextTime = math.max(0, state.timeSeconds - wrongTapPenaltySeconds);
    final updatedRed = Set<String>.from(state.redArrowIds);
    if (blockedArrow != null) updatedRed.add(blockedArrow.id);
    state = state.copyWith(timeSeconds: nextTime, redArrowIds: updatedRed);
    if (nextTime == 0) _finishGame();
  }

  void _finishGame() {
    stopTimer();
    ref.read(progressProvider.notifier).updateRapidBestScore(state.boardCount);
  }
}

final rapidProvider = NotifierProvider<RapidController, GameState>(
  RapidController.new,
);
