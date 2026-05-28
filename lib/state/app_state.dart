import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/services/supabase_data_service.dart';
import '../data/mock_data.dart';
import '../models/daily_checkin.dart';
import '../models/diet_day_plan.dart';
import '../models/fit_day.dart';
import '../models/rank_tier.dart';
import '../models/user_profile.dart';
import '../models/workout_day_plan.dart';

class AppState extends ChangeNotifier {
  AppState() {
    _initializeFallback();
  }

  final SupabaseDataService _dataService = SupabaseDataService();
  late UserProfile _user;
  final Map<FitDay, WorkoutDayPlan> _workoutPlans = {};
  final Map<FitDay, DietDayPlan> _dietPlans = {};
  final Map<FitDay, DailyCheckin> _checkins = {};

  String? _userId;
  int _weeklyPoints = 0;
  int _lifetimePoints = 8;
  bool _isLoading = false;

  bool get isLoading => _isLoading;
  String? get userId => _userId;
  UserProfile get user => _user;
  int get weeklyPoints => _weeklyPoints;
  int get lifetimePoints => _lifetimePoints;
  RankTier get currentRank => RankTier.fromPoints(_lifetimePoints);
  List<FitDay> get weekDays => FitDay.values;

  List<WorkoutDayPlan> get workoutPlans =>
      weekDays.map((day) => _workoutPlans[day]!).toList();
  List<DietDayPlan> get dietPlans =>
      weekDays.map((day) => _dietPlans[day]!).toList();
  List<DailyCheckin> get checkins =>
      weekDays.map((day) => checkinFor(day)).toList();
  static const completionCooldown = Duration(hours: 12);

  FitDay get today {
    final weekday = DateTime.now().weekday;
    return switch (weekday) {
      DateTime.monday => FitDay.monday,
      DateTime.tuesday => FitDay.tuesday,
      DateTime.wednesday => FitDay.wednesday,
      DateTime.thursday => FitDay.thursday,
      DateTime.friday => FitDay.friday,
      DateTime.saturday => FitDay.saturday,
      _ => FitDay.sunday,
    };
  }

  WorkoutDayPlan workoutFor(FitDay day) => _workoutPlans[day]!;
  DietDayPlan dietFor(FitDay day) => _dietPlans[day]!;
  DailyCheckin checkinFor(FitDay day) => _normalizedCheckin(day);

  int get weeklyScore {
    final workoutPoints = workoutPlans.where((plan) => plan.completed).length;
    final dietPoints = dietPlans.where((plan) => plan.completed).length;
    final waterPoints = checkins.where((item) => item.waterChecked).length;
    final sleepPoints = checkins.where((item) => item.sleepChecked).length;
    return workoutPoints + dietPoints + waterPoints + sleepPoints;
  }

  int get weeklyGoalCount => 28;

  int get winStreak {
    var streak = 0;
    for (final day in weekDays) {
      final workoutDone = workoutFor(day).completed;
      final dietDone = dietFor(day).completed;
      final checkin = checkinFor(day);
      final fullyDone =
          workoutDone &&
          dietDone &&
          checkin.waterChecked &&
          checkin.sleepChecked;
      if (fullyDone) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  Future<void> initialize() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    _userId = user.id;
    _isLoading = true;
    notifyListeners();

    try {
      await Future.wait([
        _loadProfile(user.id),
        _loadTodayCheckin(user.id),
        _loadWorkoutPlan(user.id),
        _loadDietPlan(user.id),
      ]);
      await _resetWeeklyPointsIfNeeded(user.id);
    } catch (error) {
      debugPrint('Erro ao inicializar AppState: $error');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void updateWorkoutPlan(FitDay day, WorkoutDayPlan plan) {
    _workoutPlans[day] = plan;
    notifyListeners();
    unawaited(_saveWorkoutPlans());
  }

  void updateDietPlan(FitDay day, DietDayPlan plan) {
    _dietPlans[day] = plan;
    notifyListeners();
    unawaited(_saveDietPlans());
  }

  void toggleWorkoutCompleted(FitDay day) {
    final previous = workoutFor(day);
    if (_isLocked(previous.completedAt)) return;
    final nextCompleted = !previous.completed;
    _workoutPlans[day] = previous.copyWith(
      completed: nextCompleted,
      completedAt: nextCompleted ? DateTime.now() : null,
      clearCompletedAt: !nextCompleted,
    );
    _awardPointDelta(previous.completed);
    notifyListeners();
    unawaited(_saveWorkoutPlans());
    unawaited(_savePoints());
  }

  void toggleDietCompleted(FitDay day) {
    final previous = dietFor(day);
    if (_isLocked(previous.completedAt)) return;
    final nextCompleted = !previous.completed;
    _dietPlans[day] = previous.copyWith(
      completed: nextCompleted,
      completedAt: nextCompleted ? DateTime.now() : null,
      clearCompletedAt: !nextCompleted,
    );
    _awardPointDelta(previous.completed);
    notifyListeners();
    unawaited(_saveDietPlans());
    unawaited(_savePoints());
  }

  void updateWater(FitDay day, double liters) {
    _checkins[day] = _normalizedCheckin(day).copyWith(
      waterLiters: liters,
      dateKey: day == today ? _todayDateKey : _checkins[day]?.dateKey,
    );
    notifyListeners();
    if (day == today) unawaited(_saveTodayCheckin());
  }

  void updateSleep(FitDay day, double hours) {
    _checkins[day] = _normalizedCheckin(day).copyWith(
      sleepHours: hours,
      dateKey: day == today ? _todayDateKey : _checkins[day]?.dateKey,
    );
    notifyListeners();
    if (day == today) unawaited(_saveTodayCheckin());
  }

  void toggleWaterChecked(FitDay day) {
    final previous = checkinFor(day);
    if (_isLocked(previous.waterCheckedAt)) return;
    final nextChecked = !previous.waterChecked;
    _checkins[day] = previous.copyWith(
      waterChecked: nextChecked,
      waterCheckedAt: nextChecked ? DateTime.now() : null,
      clearWaterCheckedAt: !nextChecked,
    );
    _awardPointDelta(previous.waterChecked);
    notifyListeners();
    if (day == today) unawaited(_saveTodayCheckin());
    unawaited(_savePoints());
  }

  void toggleSleepChecked(FitDay day) {
    final previous = checkinFor(day);
    if (_isLocked(previous.sleepCheckedAt)) return;
    final nextChecked = !previous.sleepChecked;
    _checkins[day] = previous.copyWith(
      sleepChecked: nextChecked,
      sleepCheckedAt: nextChecked ? DateTime.now() : null,
      clearSleepCheckedAt: !nextChecked,
    );
    _awardPointDelta(previous.sleepChecked);
    notifyListeners();
    if (day == today) unawaited(_saveTodayCheckin());
    unawaited(_savePoints());
  }

  void resetWeek() {
    _initializeFallback(keepProfile: true, keepPoints: true);
    _weeklyPoints = 0;
    notifyListeners();
    unawaited(_saveWorkoutPlans());
    unawaited(_saveDietPlans());
    unawaited(_saveTodayCheckin());
    unawaited(_savePoints());
  }

  Future<void> saveProfile({
    required String name,
    required double weightKg,
    required double heightCm,
    required String goal,
    String? biotype,
    String? bodyType,
    String? medicalRestrictions,
    List<String>? dietaryRestrictions,
    String? preferredDivision,
    String? preferredMethodology,
  }) async {
    final id = _userId ?? Supabase.instance.client.auth.currentUser?.id;
    if (id == null) return;

    _userId = id;
    _user = UserProfile(
      name: name,
      weightKg: weightKg.round(),
      heightCm: heightCm.round(),
      biotype: biotype ?? _user.biotype,
      bodyType: bodyType ?? _user.bodyType,
      goal: goal,
      medicalRestrictions: medicalRestrictions ?? _user.medicalRestrictions,
      preferredDivision: preferredDivision ?? _user.preferredDivision,
      preferredMethodology:
          preferredMethodology ?? _user.preferredMethodology,
    );
    notifyListeners();

    await _dataService.saveProfile(
      userId: id,
      name: name,
      weightKg: weightKg,
      heightCm: heightCm,
      goal: goal,
      dietaryRestrictions: dietaryRestrictions,
      biotype: biotype ?? _user.biotype,
      bodyType: bodyType ?? _user.bodyType,
      medicalRestrictions: medicalRestrictions,
      preferredDivision: preferredDivision ?? _user.preferredDivision,
      preferredMethodology:
          preferredMethodology ?? _user.preferredMethodology,
    );
  }

  Future<void> resetWeeklyPoints() async {
    _weeklyPoints = 0;
    notifyListeners();
    await _savePoints();
  }

  void _awardPointDelta(bool wasCompleted) {
    if (wasCompleted) {
      _lifetimePoints = (_lifetimePoints - 1).clamp(0, 9999);
      _weeklyPoints = (_weeklyPoints - 1).clamp(0, 9999);
    } else {
      _lifetimePoints += 1;
      _weeklyPoints += 1;
    }
  }

  void _initializeFallback({
    bool keepProfile = false,
    bool keepPoints = false,
  }) {
    if (!keepProfile) _user = MockData.user;
    if (!keepPoints) {
      _weeklyPoints = 0;
      _lifetimePoints = 8;
    }

    _workoutPlans
      ..clear()
      ..addAll(_defaultWorkoutPlans());

    _dietPlans
      ..clear()
      ..addAll(_defaultDietPlans());

    _checkins
      ..clear()
      ..addAll({
        for (final day in FitDay.values)
          day: DailyCheckin(day: day, waterLiters: 0, sleepHours: 0),
      });
  }

  Future<void> _loadProfile(String id) async {
    final profile = await _dataService.loadProfile(id);
    if (profile == null) return;

    _user = UserProfile(
      name: (profile['name'] as String?)?.trim().isNotEmpty == true
          ? profile['name'] as String
          : _user.name,
      weightKg: ((profile['weight_kg'] as num?)?.round()) ?? _user.weightKg,
      heightCm: ((profile['height_cm'] as num?)?.round()) ?? _user.heightCm,
      biotype: (profile['biotype'] as String?) ?? _user.biotype,
      bodyType: (profile['body_type'] as String?) ?? _user.bodyType,
      goal: (profile['goal'] as String?) ?? _user.goal,
      medicalRestrictions:
          (profile['medical_restrictions'] as String?) ??
          _user.medicalRestrictions,
      preferredDivision:
          (profile['preferred_division'] as String?) ?? _user.preferredDivision,
      preferredMethodology:
          (profile['preferred_methodology'] as String?) ??
          _user.preferredMethodology,
    );
    _weeklyPoints = (profile['weekly_points'] as int?) ?? _weeklyPoints;
    _lifetimePoints = (profile['total_points'] as int?) ?? _lifetimePoints;
  }

  Future<void> _loadTodayCheckin(String id) async {
    final checkin = await _dataService.loadTodayCheckin(id);
    if (checkin == null) return;

    final waterGlasses = (checkin['water_glasses'] as int?) ?? 0;
    final sleepHours = ((checkin['sleep_hours'] as num?)?.toDouble()) ?? 0;
    _checkins[today] = DailyCheckin(
      day: today,
      dateKey: _todayDateKey,
      waterLiters: waterGlasses / 4,
      sleepHours: sleepHours,
      waterChecked: waterGlasses >= 8,
      sleepChecked: sleepHours > 0,
    );
  }

  Future<void> _loadWorkoutPlan(String id) async {
    final plan = await _dataService.loadCurrentWorkoutPlan(id);
    if (plan == null) return;
    _workoutPlans
      ..clear()
      ..addAll({
        for (final day in FitDay.values)
          day: _workoutFromJson(day, plan[day.name] as Map<String, dynamic>?),
      });
  }

  Future<void> _loadDietPlan(String id) async {
    final plan = await _dataService.loadCurrentDietPlan(id);
    if (plan == null) return;
    _dietPlans
      ..clear()
      ..addAll({
        for (final day in FitDay.values)
          day: _dietFromJson(day, plan[day.name] as Map<String, dynamic>?),
      });
  }

  Future<void> _saveWorkoutPlans() async {
    final id = _userId;
    if (id == null) return;
    await _dataService.saveWorkoutPlan(
      userId: id,
      plan: {
        for (final entry in _workoutPlans.entries)
          entry.key.name: _workoutToJson(entry.value),
      },
    );
  }

  Future<void> _saveDietPlans() async {
    final id = _userId;
    if (id == null) return;
    await _dataService.saveDietPlan(
      userId: id,
      plan: {
        for (final entry in _dietPlans.entries)
          entry.key.name: _dietToJson(entry.value),
      },
    );
  }

  Future<void> _saveTodayCheckin() async {
    final id = _userId;
    if (id == null) return;
    final checkin = checkinFor(today);
    await _dataService.saveCheckin(
      userId: id,
      date: DateTime.now(),
      waterGlasses: (checkin.waterLiters * 4).round(),
      sleepHours: checkin.sleepHours,
      weightKg: _user.weightKg.toDouble(),
      pointsEarned: _weeklyPoints,
    );
  }

  Future<void> _savePoints() async {
    final id = _userId;
    if (id == null) return;
    await _dataService.updatePoints(
      userId: id,
      weeklyPoints: _weeklyPoints,
      totalPoints: _lifetimePoints,
      rank: currentRank.label,
      streak: winStreak,
    );
  }

  Future<void> _resetWeeklyPointsIfNeeded(String id) async {
    final preferences = await SharedPreferences.getInstance();
    final key = 'last_weekly_points_reset_$id';
    final currentWeekStart = _dateKey(_weekStart(DateTime.now()));
    final lastResetWeek = preferences.getString(key);

    if (lastResetWeek == null) {
      await preferences.setString(key, currentWeekStart);
      return;
    }

    if (lastResetWeek == currentWeekStart) return;

    _weeklyPoints = 0;
    await preferences.setString(key, currentWeekStart);
    await _savePoints();
  }

  String get _todayDateKey {
    return _dateKey(DateTime.now());
  }

  DateTime _weekStart(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return normalized.subtract(Duration(days: normalized.weekday - 1));
  }

  String _dateKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  DailyCheckin _normalizedCheckin(FitDay day) {
    final current = _checkins[day]!;

    if (day != today) return current;
    if (current.dateKey == _todayDateKey) return current;

    final reset = DailyCheckin(
      day: day,
      dateKey: _todayDateKey,
      waterLiters: 0,
      sleepHours: 0,
      waterChecked: false,
      sleepChecked: false,
    );

    _checkins[day] = reset;
    return reset;
  }

  Map<FitDay, WorkoutDayPlan> _defaultWorkoutPlans() => {
    FitDay.monday: WorkoutDayPlan(
      day: FitDay.monday,
      title: 'Push de potencia',
      focus: 'Peito, ombro e triceps',
      cardio: '12 min de caminhada inclinada',
      exercises: MockData.workout
          .map(
            (exercise) =>
                '${exercise.name} - ${exercise.sets}x${exercise.reps}',
          )
          .toList(),
      notes: 'Moderar presses se o ombro reclamar.',
    ),
    FitDay.tuesday: WorkoutDayPlan(
      day: FitDay.tuesday,
      title: 'Pull tecnico',
      focus: 'Costas e biceps',
      cardio: '15 min bike leve',
      exercises: const [
        'Puxada neutra - 4x10',
        'Remada curvada - 4x8',
        'Rosca alternada - 3x12',
      ],
      notes: 'Foco em escapula e controle.',
    ),
    FitDay.wednesday: WorkoutDayPlan(
      day: FitDay.wednesday,
      title: 'Leg day',
      focus: 'Quadriceps e posterior',
      cardio: '10 min escada',
      exercises: const [
        'Agachamento guiado - 4x10',
        'Leg press - 4x12',
        'Mesa flexora - 3x15',
      ],
      notes: 'RPE 7 a 8 e mobilidade no aquecimento.',
    ),
    FitDay.thursday: WorkoutDayPlan(
      day: FitDay.thursday,
      title: 'Core e mobilidade',
      focus: 'Abdomen, lombar e liberacao',
      cardio: '20 min zona 2',
      exercises: const [
        'Prancha - 3x40s',
        'Dead bug - 3x12',
        'Mobilidade de torax - 10 min',
      ],
      notes: 'Sessao mais leve para recuperar.',
    ),
    FitDay.friday: WorkoutDayPlan(
      day: FitDay.friday,
      title: 'Upper misto',
      focus: 'Peito, costas e bracos',
      cardio: '12 min remo',
      exercises: const [
        'Supino inclinado - 4x10',
        'Remada unilateral - 4x10',
        'Triceps testa - 3x12',
      ],
      notes: 'Treino de consolidacao da semana.',
    ),
    FitDay.saturday: WorkoutDayPlan(
      day: FitDay.saturday,
      title: 'Condicionamento',
      focus: 'Cardio e gasto calorico',
      cardio: '30 min corrida leve',
      exercises: const [
        'Circuito funcional - 4 voltas',
        'Air squat - 15 reps',
        'Burpee leve - 10 reps',
      ],
      notes: 'Controle o folego e a tecnica.',
    ),
    FitDay.sunday: WorkoutDayPlan(
      day: FitDay.sunday,
      title: 'Recuperacao ativa',
      focus: 'Descanso com movimento',
      cardio: 'Caminhada 35 min',
      exercises: const [
        'Alongamento global - 15 min',
        'Respiracao diafragmatica - 5 min',
      ],
      notes: 'Dia de baixar estresse e preparar a semana.',
    ),
  };

  Map<FitDay, DietDayPlan> _defaultDietPlans() => {
    for (final day in FitDay.values)
      day: DietDayPlan(
        day: day,
        title: 'Plano ${day.label.toLowerCase()}',
        targetCalories: 2350 + (day.index * 20),
        meals: MockData.meals
            .map(
              (meal) =>
                  '${meal.timing} - ${meal.title}: ${meal.foods.join(', ')}',
            )
            .toList(),
        notes: day == FitDay.sunday
            ? 'Flexibilizar uma refeicao sem perder proteina.'
            : 'Manter proteina alta e boa hidratacao.',
      ),
  };

  WorkoutDayPlan _workoutFromJson(FitDay day, Map<String, dynamic>? json) {
    final fallback = _defaultWorkoutPlans()[day]!;
    if (json == null) return fallback;
    return WorkoutDayPlan(
      day: day,
      title: json['title'] as String? ?? fallback.title,
      focus: json['focus'] as String? ?? fallback.focus,
      cardio: json['cardio'] as String? ?? fallback.cardio,
      exercises: List<String>.from(
        json['exercises'] as List? ?? fallback.exercises,
      ),
      notes: json['notes'] as String? ?? fallback.notes,
      completed: json['completed'] as bool? ?? fallback.completed,
      completedAt: _dateTimeFromJson(json['completedAt']),
    );
  }

  DietDayPlan _dietFromJson(FitDay day, Map<String, dynamic>? json) {
    final fallback = _defaultDietPlans()[day]!;
    if (json == null) return fallback;
    return DietDayPlan(
      day: day,
      title: json['title'] as String? ?? fallback.title,
      targetCalories: json['targetCalories'] as int? ?? fallback.targetCalories,
      meals: List<String>.from(json['meals'] as List? ?? fallback.meals),
      notes: json['notes'] as String? ?? fallback.notes,
      completed: json['completed'] as bool? ?? fallback.completed,
      completedAt: _dateTimeFromJson(json['completedAt']),
    );
  }

  Map<String, dynamic> _workoutToJson(WorkoutDayPlan plan) => {
    'title': plan.title,
    'focus': plan.focus,
    'cardio': plan.cardio,
    'exercises': plan.exercises,
    'notes': plan.notes,
    'completed': plan.completed,
    'completedAt': plan.completedAt?.toIso8601String(),
  };

  Map<String, dynamic> _dietToJson(DietDayPlan plan) => {
    'title': plan.title,
    'targetCalories': plan.targetCalories,
    'meals': plan.meals,
    'notes': plan.notes,
    'completed': plan.completed,
    'completedAt': plan.completedAt?.toIso8601String(),
  };

  bool _isLocked(DateTime? completedAt) {
    if (completedAt == null) return false;
    return DateTime.now().difference(completedAt) < completionCooldown;
  }

  DateTime? _dateTimeFromJson(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }
}
