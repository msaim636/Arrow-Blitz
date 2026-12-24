import 'package:flutter/material.dart';

import '../core/constants.dart';

/// Displays the Rapid mode countdown timer and cleared board count.
class TimerBar extends StatelessWidget {
  const TimerBar({
    super.key,
    required this.timeSeconds,
    required this.boardCount,
  });

  final int timeSeconds;
  final int boardCount;

  String _formatTime(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = safe ~/ 60;
    final secs = safe % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isWarning = timeSeconds <= 10;
    final timerColor = isWarning
        ? AppColors.wrongTap
        : Theme.of(context).colorScheme.onSurface;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _formatTime(timeSeconds),
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: 32,
                color: timerColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
        const SizedBox(height: 2),
        Text(
          'Boards: $boardCount',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}
