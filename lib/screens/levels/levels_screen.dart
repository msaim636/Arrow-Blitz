import 'dart:async';
import 'dart:convert';

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/feedback_service.dart';
import '../../logic/game_providers.dart';
import '../../logic/generator.dart';
import '../../models/game_state.dart';
import '../home/home_screen.dart';
import '../result/result_screen.dart';

/// Levels gameplay screen hosting [ArrowBlitzGame] with the precomputed
/// 250-level [ShapeBoard] and [ShapeController].
class LevelsScreen extends ConsumerStatefulWidget {
  const LevelsScreen({super.key});

  @override
  ConsumerState<LevelsScreen> createState() => _LevelsScreenState();
}

class _LevelsScreenState extends ConsumerState<LevelsScreen> {
  static ShapePack? _cachedPack;

  ShapeController? _board;
  int? _loadedLevelId;
  Object? _loadError;
  bool _navigatedToResult = false;
  bool _completedOnce = false;
  Timer? _transitionTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.immersiveSticky,
      overlays: [SystemUiOverlay.top],
    );
    final initialId =
        ref.read(levelsProvider).levelNumber.clamp(1, LevelGenerator.totalLevels);
    final pack = _cachedPack;
    if (pack != null) {
      _initBoardWithPack(pack, initialId);
    } else {
      _loadBoard(initialId);
    }
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _transitionTimer?.cancel();
    _board?.dispose();
    super.dispose();
  }

  String _snapshotKey(int levelId) => 'levels/sky-shapes-1/$levelId';

  void _initBoardWithPack(ShapePack pack, int safeId) {
    final controller = ShapeController(pack.level(safeId));
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getString(_snapshotKey(safeId));
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          controller.restore(decoded);
        }
      } catch (_) {
        // Ignore malformed or mismatched snapshots and start fresh.
      }
    }
    _board?.dispose();
    _board = controller;
    _loadedLevelId = safeId;
    _completedOnce = false;
    _navigatedToResult = false;
  }

  Future<void> _loadBoard(int levelId) async {
    final safeId = levelId.clamp(1, LevelGenerator.totalLevels);
    final cached = _cachedPack;
    if (cached != null) {
      setState(() {
        _loadError = null;
        _initBoardWithPack(cached, safeId);
      });
      return;
    }
    setState(() {
      _loadError = null;
    });
    try {
      final pack = await ShapePack.load();
      _cachedPack = pack;
      if (!mounted) return;
      final currentId =
          ref.read(levelsProvider).levelNumber.clamp(1, LevelGenerator.totalLevels);
      if (currentId != safeId) return;

      setState(() {
        _initBoardWithPack(pack, safeId);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e;
      });
    }
  }

  void _saveSnapshot(int levelId, ShapeController board) {
    final prefs = ref.read(sharedPreferencesProvider);
    unawaited(prefs.setString(_snapshotKey(levelId), jsonEncode(board.snapshot())));
  }

  void _clearSnapshot(int levelId) {
    final prefs = ref.read(sharedPreferencesProvider);
    unawaited(prefs.remove(_snapshotKey(levelId)));
  }

  void _handleCleared(int levelId) {
    if (_completedOnce || !mounted) return;
    _completedOnce = true;
    _clearSnapshot(levelId);
    ref.read(feedbackProvider).onBoardComplete();
    ref.read(levelsProvider.notifier).completeShapeLevel(levelId);
    _scheduleResultNavigation(isWin: true, levelNum: levelId);
  }

  void _scheduleResultNavigation({required bool isWin, required int levelNum}) {
    if (_navigatedToResult) return;
    _navigatedToResult = true;

    _transitionTimer = Timer(const Duration(milliseconds: 360), () {
      if (!mounted) return;
      if (!isWin) {
        _clearSnapshot(levelNum);
      }
      final nextLevel = isWin
          ? (levelNum < LevelGenerator.totalLevels ? levelNum + 1 : levelNum)
          : levelNum;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(
            isWin: isWin,
            mode: GameMode.levels,
            score: levelNum,
            bestScore: ref.read(progressProvider).unlockedLevel,
            onPrimaryAction: (resultContext, resultRef) {
              if (isWin && levelNum >= LevelGenerator.totalLevels) {
                Navigator.of(resultContext).popUntil((r) => r.isFirst);
                return;
              }
              resultRef.read(levelsProvider.notifier).startLevel(nextLevel);
              Navigator.of(resultContext).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => const LevelsScreen(),
                ),
              );
            },
          ),
        ),
      );
    });
  }

  void _showSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const SettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(levelsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final board = _board;

    ref.listen<GameState>(levelsProvider, (prev, next) {
      if (prev != null && prev.levelNumber != next.levelNumber) {
        _loadBoard(next.levelNumber);
      }
      if (next.isGameOver) {
        _scheduleResultNavigation(isWin: false, levelNum: next.levelNumber);
      }
    });

    if (_loadError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Unable to load level board.'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => _loadBoard(gameState.levelNumber),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (board == null || _loadedLevelId != gameState.levelNumber) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      body: ListenableBuilder(
        listenable: board,
        builder: (context, _) {
          final canInteract = gameState.lives > 0 && !board.cleared;
          final canHint =
              gameState.hintsRemaining > 0 && canInteract && board.hint == null;

          return ArrowBlitzGame(
            grid: ShapeBoard(
              key: ObjectKey(board),
              controller: board,
              night: isDark,
              enabled: canInteract,
              onBlocked: (_) {
                ref.read(feedbackProvider).onBlockedTap();
                ref.read(levelsProvider.notifier).handleWrongTap();
              },
              onRemoved: (_) {
                ref.read(feedbackProvider).onValidTap();
                _saveSnapshot(gameState.levelNumber, board);
              },
              onCleared: () => _handleCleared(gameState.levelNumber),
            ),
            level: gameState.levelNumber,
            arrows: board.remaining,
            lives: gameState.lives,
            maxLives: LevelsController.maxLives,
            difficulty: gameState.difficulty,
            hints: gameState.hintsRemaining,
            onBack: () => Navigator.of(context).pop(),
            onSettings: () => _showSettings(context),
            onDifficulty: () =>
                ref.read(levelsProvider.notifier).toggleGridLines(),
            onHint: canHint
                ? () {
                    if (board.requestHint()) {
                      ref.read(levelsProvider.notifier).consumeHint();
                    }
                  }
                : null,
            night: isDark,
            boardColor: isDark ? AppColors.darkSurface : Colors.white,
          );
        },
      ),
    );
  }
}
