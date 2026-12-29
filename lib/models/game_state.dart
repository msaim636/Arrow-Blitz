import 'arrow.dart';
import 'level.dart';

enum GameMode { levels, rapid }

/// Pure Dart state for an active game session.
class GameState {
  const GameState({
    required this.mode,
    required this.lives,
    required this.timeSeconds,
    required this.boardCount,
    Level? level,
    this._initialLevel,
    this.levelFactory,
    this.levelNumber = 1,
    this.difficulty = 'Easy',
    this.hintsRemaining = 3,
    this.showGridLines = false,
    this.highlightedArrowId,
    this.redArrowIds = const {},
    this.isPaused = false,
    this.isLoading = false,
  }) : assert(level != null || levelFactory != null),
       _level = level;

  final GameMode mode;
  final int lives;
  final int timeSeconds;
  final int boardCount;
  // Only the legacy rectangular controller API needs a generated campaign
  // level. HUD-only updates must never trigger this work.
  final Level? _level;
  final Level? _initialLevel;
  final Level Function()? levelFactory;
  Level get level => _level ?? levelFactory!();
  Level? get initialLevel => _initialLevel ?? levelFactory?.call();
  final int levelNumber;
  final String difficulty;
  final int hintsRemaining;
  final bool showGridLines;
  final String? highlightedArrowId;
  final Set<String> redArrowIds;
  final bool isPaused;
  final bool isLoading;

  List<Arrow> get remainingArrows => level.arrows;
  bool get isBoardComplete => !isLoading && level.arrows.isEmpty;
  bool get isGameOver =>
      (mode == GameMode.levels && lives <= 0) ||
      (mode == GameMode.rapid && timeSeconds <= 0);

  GameState copyWith({
    GameMode? mode,
    int? lives,
    int? timeSeconds,
    int? boardCount,
    Level? level,
    Level? initialLevel,
    int? levelNumber,
    String? difficulty,
    int? hintsRemaining,
    bool? showGridLines,
    String? highlightedArrowId,
    bool clearHighlight = false,
    Set<String>? redArrowIds,
    bool? isPaused,
    bool? isLoading,
  }) {
    return GameState(
      mode: mode ?? this.mode,
      lives: lives ?? this.lives,
      timeSeconds: timeSeconds ?? this.timeSeconds,
      boardCount: boardCount ?? this.boardCount,
      level: level ?? _level,
      initialLevel: initialLevel ?? _initialLevel,
      levelFactory: levelFactory,
      levelNumber: levelNumber ?? this.levelNumber,
      difficulty: difficulty ?? this.difficulty,
      hintsRemaining: hintsRemaining ?? this.hintsRemaining,
      showGridLines: showGridLines ?? this.showGridLines,
      highlightedArrowId: clearHighlight
          ? null
          : (highlightedArrowId ?? this.highlightedArrowId),
      redArrowIds: redArrowIds ?? this.redArrowIds,
      isPaused: isPaused ?? this.isPaused,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}
