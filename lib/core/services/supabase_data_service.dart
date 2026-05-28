import 'package:supabase_flutter/supabase_flutter.dart';

/// Serviço responsável por toda persistência de dados do usuário no Supabase.
/// Todas as operações são feitas com o usuário autenticado atual.
class SupabaseDataService {
  SupabaseClient get _client => Supabase.instance.client;

  Future<void> saveProfile({
    required String userId,
    required String name,
    double? weightKg,
    double? heightCm,
    String? goal,
    List<String>? dietaryRestrictions,
    String? biotype,
    String? bodyType,
    String? medicalRestrictions,
    String? preferredDivision,
    String? preferredMethodology,
  }) async {
    await _client.from('profiles').upsert({
      'id': userId,
      'name': name,
      'weight_kg': weightKg,
      'height_cm': heightCm,
      'goal': goal,
      'dietary_restrictions': dietaryRestrictions ?? [],
      'biotype': biotype,
      'body_type': bodyType ?? biotype,
      'medical_restrictions': medicalRestrictions,
      'preferred_division': preferredDivision,
      'preferred_methodology': preferredMethodology,
      'onboarding_complete': true,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<Map<String, dynamic>?> loadProfile(String userId) async {
    final response = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    return response;
  }

  Future<void> updatePoints({
    required String userId,
    required int weeklyPoints,
    required int totalPoints,
    required String rank,
    required int streak,
  }) async {
    await _client
        .from('profiles')
        .update({
          'weekly_points': weeklyPoints,
          'total_points': totalPoints,
          'current_rank': rank,
          'current_streak': streak,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', userId);
  }

  Future<void> saveCheckin({
    required String userId,
    required DateTime date,
    int waterGlasses = 0,
    double sleepHours = 0,
    double? weightKg,
    int pointsEarned = 0,
  }) async {
    await _client.from('daily_checkins').upsert({
      'user_id': userId,
      'date': _formatDate(date),
      'water_glasses': waterGlasses,
      'sleep_hours': sleepHours,
      'weight_kg': weightKg,
      'points_earned': pointsEarned,
    }, onConflict: 'user_id,date');
  }

  Future<Map<String, dynamic>?> loadTodayCheckin(String userId) async {
    final today = _formatDate(DateTime.now());
    final response = await _client
        .from('daily_checkins')
        .select()
        .eq('user_id', userId)
        .eq('date', today)
        .maybeSingle();
    return response;
  }

  Future<List<Map<String, dynamic>>> loadWeekCheckins(String userId) async {
    final weekStart = _getWeekStart(DateTime.now());
    final response = await _client
        .from('daily_checkins')
        .select()
        .eq('user_id', userId)
        .gte('date', _formatDate(weekStart))
        .order('date');
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> saveWorkoutPlan({
    required String userId,
    required Map<String, dynamic> plan,
  }) async {
    final weekStart = _formatDate(_getWeekStart(DateTime.now()));
    await _client.from('workout_plans').upsert({
      'user_id': userId,
      'week_start': weekStart,
      'plan': plan,
    }, onConflict: 'user_id,week_start');
  }

  Future<Map<String, dynamic>?> loadCurrentWorkoutPlan(String userId) async {
    final weekStart = _formatDate(_getWeekStart(DateTime.now()));
    final response = await _client
        .from('workout_plans')
        .select()
        .eq('user_id', userId)
        .eq('week_start', weekStart)
        .maybeSingle();
    return response?['plan'] as Map<String, dynamic>?;
  }

  Future<void> saveDietPlan({
    required String userId,
    required Map<String, dynamic> plan,
  }) async {
    final weekStart = _formatDate(_getWeekStart(DateTime.now()));
    await _client.from('diet_plans').upsert({
      'user_id': userId,
      'week_start': weekStart,
      'plan': plan,
    }, onConflict: 'user_id,week_start');
  }

  Future<Map<String, dynamic>?> loadCurrentDietPlan(String userId) async {
    final weekStart = _formatDate(_getWeekStart(DateTime.now()));
    final response = await _client
        .from('diet_plans')
        .select()
        .eq('user_id', userId)
        .eq('week_start', weekStart)
        .maybeSingle();
    return response?['plan'] as Map<String, dynamic>?;
  }

  Future<void> saveChatMessage({
    required String userId,
    required String role,
    required String content,
  }) async {
    await _client.from('chat_history').insert({
      'user_id': userId,
      'role': role,
      'content': content,
    });
  }

  Future<List<Map<String, dynamic>>> loadChatHistory(
    String userId, {
    int limit = 50,
  }) async {
    final response = await _client
        .from('chat_history')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(response).reversed.toList();
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  DateTime _getWeekStart(DateTime date) {
    final weekday = date.weekday;
    return DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(Duration(days: weekday - 1));
  }
}
