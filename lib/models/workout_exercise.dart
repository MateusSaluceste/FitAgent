class WorkoutExercise {
  WorkoutExercise({
    required this.name,
    required this.muscleGroup,
    required this.sets,
    required this.reps,
    required this.suggestedLoad,
    required this.tip,
    required this.equipment,
  });

  final String name;
  final String muscleGroup;
  final int sets;
  final int reps;
  final String suggestedLoad;
  final String tip;
  final String equipment;
}
