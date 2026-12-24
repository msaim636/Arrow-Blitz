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
    required this.level,
    this.initialLevel,
    this.levelNumber = 1,
    this.difficulty = 'Easy',
    this.hintsRemaining = 3,
    this.showGridLines = false,
    this.highlightedArrowId,
    this.redArrowIds = const {},
    this.isPaused = false,
    this.isLoading = false,
  });

  final GameMode mode;
  final int lives;
  final int timeSeconds;
  final int boardCount;
  final Level level;
  final Level? initialLevel;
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
      level: level ?? this.level,
      initialLevel: initialLevel ?? this.initialLevel,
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
