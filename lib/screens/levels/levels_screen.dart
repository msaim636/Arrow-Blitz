import 'dart:async';
import 'dart:convert';

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/feedback_service.dart';
import '../../logic/game_providers.dart';
import '../../models/arrow.dart';
import '../../models/game_state.dart';
import '../../models/level.dart';
import '../home/home_screen.dart';
import '../result/result_screen.dart';

/// Levels gameplay screen hosting [ArrowBlitzGame] with the precomputed
/// 300-level [ShapeBoard] and [ShapeController].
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
    final initialId =
        ref.read(levelsProvider).levelNumber.clamp(1, ShapePack.count);
    final pack = _cachedPack;
    if (pack != null) {
      _initBoardWithPack(pack, initialId);
    } else {
      _loadBoard(initialId);
    }
  }

  @override
  void dispose() {
    _transitionTimer?.cancel();
    _board?.dispose();
    super.dispose();
  }

  String _snapshotKey(int levelId) => 'levels/${ShapePack.version}/$levelId';
  String _v2SnapshotKey(int levelId) =>
      'levels/${ShapePack.earlier300}/$levelId';
  String _legacySnapshotKey(int previousId) =>
      'levels/${ShapePack.previousVersion}/$previousId';

  bool _tryMigrateSnapshot({
    required ShapePack pack,
    required ShapeController controller,
    required String sourceVersion,
    required String sourceKey,
    required int targetId,
  }) {
    final prefs = ref.read(sharedPreferencesProvider);
    final oldRaw = prefs.getString(sourceKey);
    if (oldRaw == null) return false;
    try {
      final decoded = jsonDecode(oldRaw);
      if (decoded is Map<String, dynamic>) {
        final migrated = ShapeSaveMap(sourceVersion).snapshot(pack, decoded);
        if (migrated != null && controller.restore(migrated)) {
          unawaited(
            prefs.setString(_snapshotKey(targetId), jsonEncode(migrated)),
          );
          return true;
        }
      }
    } catch (_) {
      // Preserve old raw backup and open a clean board.
    }
    return false;
  }

  void _initBoardWithPack(ShapePack pack, int safeId) {
    final shapeLevel = pack.level(safeId);
    final controller = ShapeController(shapeLevel);
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getString(_snapshotKey(safeId));
    var restored = false;
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          restored = controller.restore(decoded);
        }
      } catch (_) {
        // Ignore malformed or mismatched snapshots and start fresh.
      }
    }
    // Migrate sky-shapes-2 snapshots only for unchanged boards 51..300.
    if (!restored && safeId > ShapePack.introCount) {
      restored = _tryMigrateSnapshot(
        pack: pack,
        controller: controller,
        sourceVersion: ShapePack.earlier300,
        sourceKey: _v2SnapshotKey(safeId),
        targetId: safeId,
      );
    }
    // Migrate legacy sky-shapes-1 snapshot for levels 51..300 on demand.
    if (!restored && shapeLevel.previousId != null) {
      _tryMigrateSnapshot(
        pack: pack,
        controller: controller,
        sourceVersion: ShapePack.previousVersion,
        sourceKey: _legacySnapshotKey(shapeLevel.previousId!),
        targetId: safeId,
      );
    }
    _board?.dispose();
    _board = controller;
    _loadedLevelId = safeId;
    _completedOnce = false;
    _navigatedToResult = false;
  }

  Future<void> _loadBoard(int levelId) async {
    final safeId = levelId.clamp(1, ShapePack.count);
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
          ref.read(levelsProvider).levelNumber.clamp(1, ShapePack.count);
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
    ref.read(levelsProvider.notifier).completeShapeLevel(levelId);
    _scheduleResultNavigation(isWin: true, levelNum: levelId);
  }

  Level _shapeToPreviewLevel(ShapeLevel shape) {
    final arrows = <Arrow>[];
    for (var i = 0; i < shape.paths.length; i++) {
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
      arrows.add(
        Arrow(
          id: 'preview_${shape.id}_$i',
          cells: cells,
          direction: dir,
          colorValue: 0xFF0B2A59,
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

  void _scheduleResultNavigation({required bool isWin, required int levelNum}) {
    if (_navigatedToResult) return;
    _navigatedToResult = true;
    final preview =
        isWin && _board != null ? _shapeToPreviewLevel(_board!.level) : null;

    _transitionTimer = Timer(const Duration(milliseconds: 360), () {
      if (!mounted) return;
      if (!isWin) {
        _clearSnapshot(levelNum);
      }
      final nextLevel = isWin
          ? (levelNum < ShapePack.count ? levelNum + 1 : levelNum)
          : levelNum;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(
            isWin: isWin,
            mode: GameMode.levels,
            score: levelNum,
            bestScore: ref.read(progressProvider).unlockedLevel,
            previewLevel: preview,
            onPrimaryAction: (resultContext, resultRef) {
              if (isWin && levelNum >= ShapePack.count) {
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

  /// Rewarded Ad slot for earning +1 hint when free hints run out.
  /// Replace the dialog body with your ad SDK (e.g. AdMob RewardedAd) call.
  Future<void> _showRewardedHintAd(
    BuildContext context,
    ShapeController board,
  ) async {
    final earned = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(
          children: [
            Icon(
              Icons.play_circle_filled_rounded,
              color: Color(0xFFFF8A00),
              size: 28,
            ),
            SizedBox(width: 8),
            Text('Get a Free Hint'),
          ],
        ),
        content: const Text(
          'Watch a short ad to unlock +1 hint for this level.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              ref.read(feedbackProvider).onButtonTap();
              Navigator.of(dialogContext).pop(false);
            },
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0879E8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            onPressed: () {
              ref.read(feedbackProvider).onButtonTap();
              Navigator.of(dialogContext).pop(true);
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Watch Ad'),
          ),
        ],
      ),
    );
    if (earned == true && mounted) {
      ref.read(levelsProvider.notifier).addHint(1);
      if (board.hint == null && board.requestHint()) {
        ref.read(levelsProvider.notifier).consumeHint();
      }
    }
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
                  onPressed: () {
                    ref.read(feedbackProvider).onButtonTap();
                    _loadBoard(gameState.levelNumber);
                  },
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
              onCue: (cue) => ref.read(feedbackProvider).playShapeCue(cue),
              onBlocked: (_) {
                ref.read(levelsProvider.notifier).handleWrongTap();
                if (ref.read(levelsProvider).lives > 0) {
                  _saveSnapshot(gameState.levelNumber, board);
                }
              },
              onRemoved: (_) {
                _saveSnapshot(gameState.levelNumber, board);
              },
              onCleared: () => _handleCleared(gameState.levelNumber),
            ),
            level: gameState.levelNumber,
            arrows: board.remaining,
            lives: gameState.lives,
            maxLives: LevelsController.maxLives,
            difficulty: board.level.difficulty,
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
            onWatchAdForHint:
                canInteract ? () => _showRewardedHintAd(context, board) : null,
            night: isDark,
            boardColor: isDark ? AppColors.darkSurface : Colors.white,
          );
        },
      ),
    );
  }
}
