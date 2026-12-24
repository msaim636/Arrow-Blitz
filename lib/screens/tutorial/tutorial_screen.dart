import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback_service.dart';
import '../../logic/game_providers.dart';
import '../../models/arrow.dart';
import '../../models/level.dart';
import '../../widgets/board_painter.dart';
import '../levels/levels_screen.dart';

/// First-time interactive tutorial with 3 arrows and an animated hand pointer.
class TutorialScreen extends ConsumerStatefulWidget {
  const TutorialScreen({super.key});

  @override
  ConsumerState<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends ConsumerState<TutorialScreen>
    with SingleTickerProviderStateMixin {
  late Level _level;
  late AnimationController _handController;
  Timer? _finishTimer;

  @override
  void initState() {
    super.initState();
    _level = const Level(
      rows: 3,
      columns: 3,
      arrows: [
        Arrow(
          id: 't1',
          cells: [GridCell(0, 0), GridCell(0, 1), GridCell(0, 2)],
          direction: ArrowDirection.right,
        ),
        Arrow(
          id: 't2',
          cells: [GridCell(1, 2), GridCell(1, 1), GridCell(1, 0)],
          direction: ArrowDirection.left,
        ),
        Arrow(
          id: 't3',
          cells: [GridCell(2, 0), GridCell(2, 1), GridCell(2, 2)],
          direction: ArrowDirection.right,
        ),
      ],
    );

    _handController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _finishTimer?.cancel();
    _handController.dispose();
    super.dispose();
  }

  void _onArrowExited(Arrow arrow) {
    ref.read(feedbackProvider).onValidTap();
    setState(() {
      _level = _level.copyWith(
        arrows: _level.arrows.where((a) => a.id != arrow.id).toList(),
      );
    });

    if (_level.arrows.isEmpty) {
      ref.read(feedbackProvider).onBoardComplete();
      ref.read(progressProvider.notifier).completeTutorial();
      _finishTimer = Timer(const Duration(milliseconds: 420), () {
        if (!mounted) return;
        ref.read(levelsProvider.notifier).startLevel(1);
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const LevelsScreen()),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = _level.arrows.isNotEmpty ? _level.arrows.first : null;
    final cleared = 3 - _level.arrows.length;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              Row(
                children: [
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      ref.read(progressProvider.notifier).completeTutorial();
                      ref.read(levelsProvider.notifier).startLevel(1);
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) => const LevelsScreen(),
                        ),
                      );
                    },
                    child: const Text('Skip'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'How to Play',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Tap the arrow where the hand points to slide it out! ($cleared / 3)',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              Expanded(
                child: Center(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final boardSide = math.min(
                        260.0,
                        math.min(constraints.maxWidth, constraints.maxHeight),
                      );
                      final cellSize = boardSide / _level.columns;

                      return SizedBox(
                        width: boardSide,
                        height: boardSide,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            BoardView(
                              level: _level,
                              maxBoardSide: boardSide,
                              highlightedArrowId: target?.id,
                              onArrowExit: (arrow, _) => _onArrowExited(arrow),
                              onArrowBlocked: (_, _) {},
                            ),
                            if (target != null)
                              AnimatedBuilder(
                                animation: _handController,
                                builder: (context, _) {
                                  final t = Curves.easeInOut
                                      .transform(_handController.value);
                                  final head = target.head;
                                  final left =
                                      (head.col + 0.5) * cellSize - 16;
                                  final top =
                                      (head.row + 0.5) * cellSize + (t * 10);

                                  return Positioned(
                                    left: left,
                                    top: top,
                                    child: IgnorePointer(
                                      child: Transform.scale(
                                        scale: 1.0 - (t * 0.12),
                                        child: Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF1D9BF0)
                                                .withValues(alpha: 0.18),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.touch_app_rounded,
                                            size: 32,
                                            color: Color(0xFF1D9BF0),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
