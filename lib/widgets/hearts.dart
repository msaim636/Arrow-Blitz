import 'package:flutter/material.dart';

import '../core/constants.dart';

/// Displays remaining lives (out of [totalLives]) as hearts.
class HeartsBar extends StatelessWidget {
  const HeartsBar({
    super.key,
    required this.lives,
    this.totalLives = 3,
  });

  final int lives;
  final int totalLives;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(totalLives, (index) {
        final active = index < lives;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Icon(
            active ? Icons.favorite : Icons.favorite_border,
            size: 20,
            color: active ? AppColors.wrongTap : AppColors.emptyDot,
          ),
        );
      }),
    );
  }
}
