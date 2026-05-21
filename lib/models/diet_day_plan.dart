import 'fit_day.dart';

class DietDayPlan {
  DietDayPlan({
    required this.day,
    required this.title,
    required this.targetCalories,
    required this.meals,
    required this.notes,
    this.completed = false,
    this.completedAt,
  });

  final FitDay day;
  final String title;
  final int targetCalories;
  final List<String> meals;
  final String notes;
  final bool completed;
  final DateTime? completedAt;

  DietDayPlan copyWith({
    String? title,
    int? targetCalories,
    List<String>? meals,
    String? notes,
    bool? completed,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    return DietDayPlan(
      day: day,
      title: title ?? this.title,
      targetCalories: targetCalories ?? this.targetCalories,
      meals: meals ?? this.meals,
      notes: notes ?? this.notes,
      completed: completed ?? this.completed,
      completedAt: clearCompletedAt ? null : completedAt ?? this.completedAt,
    );
  }
}
