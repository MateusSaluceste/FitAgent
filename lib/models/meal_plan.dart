class MealPlan {
  MealPlan({
    required this.title,
    required this.calories,
    required this.timing,
    required this.foods,
    required this.macroFocus,
  });

  final String title;
  final int calories;
  final String timing;
  final List<String> foods;
  final String macroFocus;
}
