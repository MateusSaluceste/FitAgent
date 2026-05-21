import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

enum RankTier {
  unranked,
  bronze,
  silver,
  gold,
  diamond,
  master,
  trainingMonk;

  String get label => switch (this) {
        RankTier.unranked => 'Sem rank',
        RankTier.bronze => 'Bronze',
        RankTier.silver => 'Prata',
        RankTier.gold => 'Ouro',
        RankTier.diamond => 'Diamante',
        RankTier.master => 'Mestre',
        RankTier.trainingMonk => 'Monge dos Treino',
      };

  Color get color => switch (this) {
        RankTier.unranked => AppColors.textSecondary,
        RankTier.bronze => const Color(0xFFB87333),
        RankTier.silver => const Color(0xFFC0C0C0),
        RankTier.gold => const Color(0xFFFFD166),
        RankTier.diamond => const Color(0xFF6FE7FF),
        RankTier.master => const Color(0xFFB56CFF),
        RankTier.trainingMonk => const Color(0xFF0B0B0D),
      };

  static RankTier fromPoints(int points) {
    if (points >= 180) return RankTier.trainingMonk;
    if (points >= 130) return RankTier.master;
    if (points >= 90) return RankTier.diamond;
    if (points >= 60) return RankTier.gold;
    if (points >= 35) return RankTier.silver;
    if (points >= 15) return RankTier.bronze;
    return RankTier.unranked;
  }
}
