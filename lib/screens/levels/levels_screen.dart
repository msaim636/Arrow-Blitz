import 'dart:async';
import 'dart:convert';

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/feedback_service.dart';
import '../../game/flame_board_view.dart';
import '../../logic/campaign_board.dart';
import '../../logic/game_providers.dart';
import '../../models/game_state.dart';
import '../home/home_screen.dart';
import '../result/result_screen.dart';

/// Levels gameplay screen hosting [ArrowBlitzGame] with the precomputed
/// campaign pack and [FlameBoardView] renderer.
class LevelsScreen extends ConsumerStatefulWidget {
  const LevelsScreen({super.key});

  @override
  ConsumerState<LevelsScreen> createState() => _LevelsScreenState();
}

class _LevelsScreenState extends ConsumerState<LevelsScreen> {
  static ShapePack? _cachedPack;

  ShapeController? _board;
  final _remaining = ValueNotifier<int>(0);
  bool _hasHint = false;
  late final AppLifecycleListener _lifecycle;
  Timer? _saveTimer;
  late final _prefs = ref.read(sharedPreferencesProvider);
  int? _loadedLevelId;
  Object? _loadError;
  bool _navigatedToResult = false;
  bool _completedOnce = false;
  bool _drainingSaves = false;
  final Map<int, Map<String, dynamic>?> _pendingSaves = {};
  Timer? _transitionTimer;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onInactive: _flushSaves,
      onHide: _flushSaves,
      onPause: _flushSaves,
    );
    final initialId = ref
        .read(levelsProvider)
        .levelNumber
        .clamp(1, ShapePack.count);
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
    _lifecycle.dispose();
    _flushSaves();
    _remaining.dispose();
    _board?.dispose();
    super.dispose();
  }

  String _snapshotKey(int levelId) => 'levels/${ShapePack.version}/$levelId';

  void _initBoardWithPack(ShapePack pack, int safeId) {
    final shapeLevel = pack.level(safeId);
    final controller = ShapeController(shapeLevel);
    final prefs = _prefs;
    final raw = prefs.getString(_snapshotKey(safeId));
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final migrated = ShapeSaveMap(ShapePack.version).snapshot(pack, decoded);
          if (migrated != null) {
            controller.restore(migrated);
          }
        }
      } catch (_) {
        // Ignore malformed or mismatched snapshots and start fresh.
      }
    }
    // A completed snapshot from an interrupted old build is unplayable.
    if (controller.cleared) {
      controller.reset();
      _clearSnapshot(safeId);
    }
    _board?.dispose();
    _board = controller;
    _remaining.value = controller.remaining;
    _hasHint = controller.hint != null;
    controller.addListener(_updateHud);
    _loadedLevelId = safeId;
    _completedOnce = false;
    _navigatedToResult = false;
  }

  void _updateHud() {
    final b = _board;
    if (!mounted || b == null) return;
    _remaining.value = b.remaining;
    final hint = b.hint != null;
    if (_hasHint != hint || b.cleared) {
      setState(() => _hasHint = hint);
    }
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
      final currentId = ref
          .read(levelsProvider)
          .levelNumber
          .clamp(1, ShapePack.count);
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
    // Capture an immutable snapshot immediately so overlapping exits never block
    // the next tap or race out of order on disk.
    if (board.cleared) return;
    _pendingSaves[levelId] = board.snapshot();
    // Coalesce rapid move bursts. Leave, background and clear flush now.
    _saveTimer ??= Timer(const Duration(milliseconds: 120), _flushSaves);
  }

  void _clearSnapshot(int levelId) {
    _pendingSaves[levelId] = null;
    _flushSaves();
  }

  void _flushSaves() {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (_pendingSaves.isNotEmpty) unawaited(_drainSaves());
  }

  Future<void> _drainSaves() async {
    if (_drainingSaves) return;
    _drainingSaves = true;
    try {
      final prefs = _prefs;
      while (_pendingSaves.isNotEmpty) {
        final levelId = _pendingSaves.keys.first;
        final snap = _pendingSaves.remove(levelId);
        if (snap == null) {
          await prefs.remove(_snapshotKey(levelId));
        } else {
          await prefs.setString(_snapshotKey(levelId), jsonEncode(snap));
        }
      }
    } finally {
      _drainingSaves = false;
    }
  }

  void _handleCleared(int levelId) {
    if (_completedOnce || !mounted) return;
    _completedOnce = true;
    _clearSnapshot(levelId);
    ref.read(levelsProvider.notifier).completeShapeLevel(levelId);
    _scheduleResultNavigation(isWin: true, levelNum: levelId);
  }

  void _scheduleResultNavigation({required bool isWin, required int levelNum}) {
    if (_navigatedToResult) return;
    _navigatedToResult = true;
    if (!isWin) _clearSnapshot(levelNum);
    final preview = isWin && _board != null
        ? campaignBoard(_board!.level)
        : null;

    _transitionTimer = Timer(const Duration(milliseconds: 360), () {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final unlocked = ref.read(progressProvider).unlockedLevel;
      final nextLevel = isWin
          ? (levelNum < ShapePack.count ? levelNum + 1 : levelNum)
          : levelNum;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(
            isWin: isWin,
            mode: GameMode.levels,
            score: levelNum,
            bestScore: unlocked,
            previewLevel: preview,
            onPrimaryAction: (resultContext, resultRef) {
              if (isWin && levelNum >= ShapePack.count) {
                Navigator.of(resultContext).popUntil((r) => r.isFirst);
                return;
              }
              resultRef.read(levelsProvider.notifier).startLevel(nextLevel);
              Navigator.of(resultContext).pushReplacement(
                MaterialPageRoute<void>(builder: (_) => const LevelsScreen()),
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
    if (_navigatedToResult) return;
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
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final canInteract = gameState.lives > 0 && !board.cleared;
    final canHint = gameState.hintsRemaining > 0 && canInteract && !_hasHint;
    return Scaffold(
      body: ArrowBlitzGame(
        grid: FlameBoardView(
          key: ObjectKey(board),
          controller: board,
          night: isDark,
          enabled: gameState.lives > 0,
          paused: ModalRoute.isCurrentOf(context) == false,
          queueSafeFollowUp: true,
          autoExitRed: true,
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
        arrowCount: _remaining,
        lives: gameState.lives,
        maxLives: LevelsController.maxLives,
        difficulty: board.level.difficulty,
        hints: gameState.hintsRemaining,
        onBack: () => Navigator.of(context).pop(),
        onSettings: () => _showSettings(context),
        onDifficulty: () => ref.read(levelsProvider.notifier).toggleGridLines(),
        onHint: canHint
            ? () {
                if (board.requestHint()) {
                  ref.read(levelsProvider.notifier).consumeHint();
                }
              }
            : null,
        onWatchAdForHint: canInteract
            ? () => _showRewardedHintAd(context, board)
            : null,
        night: isDark,
        boardColor: isDark ? AppColors.darkSurface : Colors.white,
      ),
    );
  }
}
