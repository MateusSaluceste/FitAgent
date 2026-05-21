import 'fit_day.dart';

class WorkoutDayPlan {
  WorkoutDayPlan({
    required this.day,
    required this.title,
    required this.focus,
    required this.cardio,
    required this.exercises,
    required this.notes,
    this.completed = false,
    this.completedAt,
  });

  final FitDay day;
  final String title;
  final String focus;
  final String cardio;
  final List<String> exercises;
  final String notes;
  final bool completed;
  final DateTime? completedAt;

  WorkoutDayPlan copyWith({
    String? title,
    String? focus,
    String? cardio,
    List<String>? exercises,
    String? notes,
    bool? completed,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    return WorkoutDayPlan(
      day: day,
      title: title ?? this.title,
      focus: focus ?? this.focus,
      cardio: cardio ?? this.cardio,
      exercises: exercises ?? this.exercises,
      notes: notes ?? this.notes,
      completed: completed ?? this.completed,
      completedAt: clearCompletedAt ? null : completedAt ?? this.completedAt,
    );
  }
}
