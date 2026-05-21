class DailySummary {
  DailySummary({
    required this.readinessScore,
    required this.dailyFocus,
    required this.caloriesTarget,
    required this.waterIntakeLiters,
    required this.coachInsight,
  });

  final int readinessScore;
  final String dailyFocus;
  final int caloriesTarget;
  final double waterIntakeLiters;
  final String coachInsight;
}
