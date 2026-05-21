import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../models/rank_tier.dart';

class RankFlareBadge extends StatelessWidget {
  const RankFlareBadge({
    super.key,
    required this.rank,
    this.size = 92,
  });

  final RankTier rank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final glowColor = rank.color;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            glowColor.withValues(alpha: rank == RankTier.trainingMonk ? 0.65 : 0.42),
            glowColor.withValues(alpha: 0.18),
            Colors.transparent,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: glowColor.withValues(alpha: 0.42),
            blurRadius: 28,
            spreadRadius: 3,
          ),
        ],
      ),
      child: Container(
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: rank == RankTier.trainingMonk ? const Color(0xFF050505) : Colors.black,
          border: Border.all(color: glowColor, width: 2.2),
        ),
        child: Icon(
          PhosphorIcons.fire(PhosphorIconsStyle.fill),
          color: rank == RankTier.trainingMonk ? Colors.white : glowColor,
          size: size * 0.36,
        ),
      ),
    );
  }
}
