import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';
import '../../models/chat_message.dart';
import '../../models/diet_day_plan.dart';
import '../../models/fit_day.dart';
import '../../models/workout_day_plan.dart';

typedef AuthTokenProvider = String? Function();

String? _defaultSupabaseToken() {
  if (!AppConfig.supabaseConfigured) return null;
  try {
    return Supabase.instance.client.auth.currentSession?.accessToken;
  } catch (_) {
    return null;
  }
}

class CoachApiException implements Exception {
  CoachApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'CoachApiException($statusCode): $message';
}

class CoachApiService {
  CoachApiService({AuthTokenProvider? tokenProvider, http.Client? client})
    : _tokenProvider = tokenProvider ?? _defaultSupabaseToken,
      _client = client ?? http.Client();

  final http.Client _client;
  final AuthTokenProvider? _tokenProvider;

  Map<String, String> _headers() {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = _tokenProvider?.call();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<String> sendChatMessage({
    required String message,
    required List<ChatMessage> history,
  }) async {
    final response = await _client.post(
      Uri.parse('${AppConfig.apiBaseUrl}/coach/chat'),
      headers: _headers(),
      body: jsonEncode({
        'message': message,
        'history': history
            .map(
              (item) => {
                'role': item.isUser ? 'user' : 'assistant',
                'text': item.text,
              },
            )
            .toList(),
      }),
    );

    return _extractField(response, 'reply');
  }

  Future<String> generateDietPlan(String preferences) async {
    final response = await _client.post(
      Uri.parse('${AppConfig.apiBaseUrl}/coach/diet'),
      headers: _headers(),
      body: jsonEncode({'preferences': preferences}),
    );

    return _extractField(response, 'plan');
  }

  Future<Map<FitDay, DietDayPlan>> generateStructuredDietPlan(
    String preferences,
  ) async {
    final rawPlan = await generateDietPlan(preferences);
    return parseDietPlan(rawPlan);
  }

  Future<String> generateWorkoutPlan(String preferences) async {
    final response = await _client.post(
      Uri.parse('${AppConfig.apiBaseUrl}/coach/workout'),
      headers: _headers(),
      body: jsonEncode({'preferences': preferences}),
    );

    return _extractField(response, 'plan');
  }

  Future<Map<FitDay, WorkoutDayPlan>> generateStructuredWorkoutPlan(
    String preferences,
  ) async {
    final rawPlan = await generateWorkoutPlan(preferences);
    return parseWorkoutPlan(rawPlan);
  }

  Future<String> generateRecoveryCheck({
    required double waterLiters,
    required double sleepHours,
    required String profileSummary,
  }) async {
    final response = await _client.post(
      Uri.parse('${AppConfig.apiBaseUrl}/coach/recovery-check'),
      headers: _headers(),
      body: jsonEncode({
        'waterLiters': waterLiters,
        'sleepHours': sleepHours,
        'profileSummary': profileSummary,
      }),
    );

    return _extractField(response, 'analysis');
  }

  Future<String> estimateCalories({
    required String description,
    String? imageBase64,
    String? mimeType,
  }) async {
    final response = await _client.post(
      Uri.parse('${AppConfig.apiBaseUrl}/coach/calorie-estimate'),
      headers: _headers(),
      body: jsonEncode({
        'description': description,
        'imageBase64': imageBase64,
        'mimeType': mimeType,
      }),
    );

    return _extractField(response, 'result');
  }

  String _extractField(http.Response response, String field) {
    Map<String, dynamic>? body;
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) body = decoded;
      } catch (e) {
        debugPrint(
          'CoachApi: failed to decode body (${response.statusCode}): $e',
        );
      }
    }

    final isSuccess = response.statusCode >= 200 && response.statusCode < 300;
    if (isSuccess && body != null) {
      final value = body[field];
      if (value is String && value.trim().isNotEmpty) return value;
    }

    final serverMessage = body?['message'];
    final hint = serverMessage is String
        ? serverMessage
        : (serverMessage is List && serverMessage.isNotEmpty
              ? serverMessage.join(' | ')
              : null);

    final fallback = isSuccess
        ? 'Backend respondeu mas sem o campo "$field".'
        : 'Backend respondeu HTTP ${response.statusCode}.';

    throw CoachApiException(hint ?? fallback, statusCode: response.statusCode);
  }

  @visibleForTesting
  static Map<FitDay, WorkoutDayPlan> parseWorkoutPlan(String rawPlan) {
    final decoded = _decodeJsonObject(rawPlan);
    final weeklyTip =
        _stringValue(decoded['tip']) ??
        _stringValue(decoded['weekly_notes']) ??
        _firstString(decoded['tips']);
    final plans = <FitDay, WorkoutDayPlan>{};

    final days = decoded['days'];
    if (days is List) {
      for (final item in days) {
        if (item is! Map) continue;
        final day = _fitDayFromLabel(_stringValue(item['day']));
        if (day == null) continue;

        final rawExercises = item['exercises'];
        final exercises = <String>[];
        final focus = _stringValue(item['muscle_group']);
        final notes = <String>[];

        if (rawExercises is List) {
          for (final rawExercise in rawExercises) {
            if (rawExercise is! Map) continue;
            final name = _stringValue(rawExercise['name']) ?? 'Exercicio';
            final sets = _intValue(rawExercise['sets']);
            final reps = _stringValue(rawExercise['reps']);
            final restSeconds = _intValue(rawExercise['rest_seconds']);
            final note = _stringValue(rawExercise['notes']);
            if (note != null) notes.add(note);

            final details = [
              if (sets != null) '${sets}x',
              ?reps,
              if (restSeconds != null) 'descanso ${restSeconds}s',
            ].join(' ');
            exercises.add(details.isEmpty ? name : '$name - $details');
          }
        }

        plans[day] = WorkoutDayPlan(
          day: day,
          title: 'Treino de ${day.label.toLowerCase()}',
          focus: focus ?? 'Plano personalizado pela IA',
          cardio: 'Aquecimento leve de 8 a 12 min',
          exercises: exercises.isEmpty
              ? ['Plano indisponivel para este dia']
              : exercises,
          notes: notes.isNotEmpty
              ? notes.first
              : (weeklyTip ??
                    'Ajuste carga e descanso conforme sua recuperacao.'),
        );
      }

      for (final day in FitDay.values) {
        plans.putIfAbsent(
          day,
          () => WorkoutDayPlan(
            day: day,
            title: 'Treino de ${day.label.toLowerCase()}',
            focus: 'Sem treino planejado',
            cardio: 'Opcional',
            exercises: const ['Descanso ou mobilidade leve'],
            notes: weeklyTip ?? 'Siga o plano dos dias prescritos.',
          ),
        );
      }
      return plans;
    }

    for (final day in FitDay.values) {
      final rawDay = decoded[_jsonKeyForDay(day)];
      final exercises = <String>[];
      final focus = <String>{};
      final notes = <String>[];

      if (rawDay is List) {
        for (final item in rawDay) {
          if (item is! Map) continue;
          final exercise = _stringValue(item['exercise']) ?? 'Exercicio';
          final sets = _intValue(item['sets']);
          final reps = _stringValue(item['reps']);
          final restSeconds = _intValue(item['rest_seconds']);
          final note = _stringValue(item['notes']);
          final muscle = _stringValue(item['muscle_group']);

          if (muscle != null) focus.add(muscle);
          if (note != null) notes.add(note);

          final details = [
            if (sets != null) '${sets}x',
            ?reps,
            if (restSeconds != null) 'descanso ${restSeconds}s',
          ].join(' ');
          exercises.add(details.isEmpty ? exercise : '$exercise - $details');
        }
      }

      plans[day] = WorkoutDayPlan(
        day: day,
        title: 'Treino de ${day.label.toLowerCase()}',
        focus: focus.isEmpty ? 'Plano personalizado pela IA' : focus.join(', '),
        cardio: 'Aquecimento leve de 8 a 12 min',
        exercises: exercises.isEmpty
            ? ['Plano indisponivel para este dia']
            : exercises,
        notes: notes.isNotEmpty
            ? notes.first
            : (weeklyTip ??
                  'Ajuste carga e descanso conforme sua recuperacao.'),
      );
    }

    return plans;
  }

  @visibleForTesting
  static Map<FitDay, DietDayPlan> parseDietPlan(String rawPlan) {
    final decoded = _decodeJsonObject(rawPlan);
    final weeklyTip =
        _stringValue(decoded['tip']) ?? _firstString(decoded['tips']);
    final plans = <FitDay, DietDayPlan>{};

    final days = decoded['days'];
    if (days is List) {
      for (final item in days) {
        if (item is! Map) continue;
        final day = _fitDayFromLabel(_stringValue(item['day']));
        if (day == null) continue;

        final meals = <String>[];
        final rawMeals = item['meals'];
        if (rawMeals is List) {
          for (final rawMeal in rawMeals) {
            if (rawMeal is! Map) continue;
            final time = _stringValue(rawMeal['time']);
            final name = _stringValue(rawMeal['name']) ?? 'Refeicao';
            final foods = rawMeal['foods'] is List
                ? List<String>.from(rawMeal['foods'] as List)
                : <String>[];
            final macros = _stringValue(rawMeal['macros']);
            final calories = _intValue(rawMeal['calories']);
            meals.add(
              [
                ?time,
                name,
                if (foods.isNotEmpty) foods.join(', '),
                ?macros,
                if (calories != null) '$calories kcal',
              ].join(' | '),
            );
          }
        }

        plans[day] = DietDayPlan(
          day: day,
          title: 'Dieta de ${day.label.toLowerCase()}',
          targetCalories: _intValue(item['total_calories']) ?? 2200,
          meals: meals.isEmpty ? ['Plano indisponivel para este dia'] : meals,
          notes: weeklyTip ?? 'Priorize proteina, hidratacao e consistencia.',
        );
      }

      for (final day in FitDay.values) {
        plans.putIfAbsent(
          day,
          () => DietDayPlan(
            day: day,
            title: 'Dieta de ${day.label.toLowerCase()}',
            targetCalories: 2200,
            meals: const ['Siga o padrao alimentar dos dias planejados'],
            notes: weeklyTip ?? 'Mantenha consistencia e hidratacao.',
          ),
        );
      }
      return plans;
    }

    for (final day in FitDay.values) {
      final rawDay = decoded[_jsonKeyForDay(day)];
      final meals = <String>[];
      var totalCalories = 0;

      if (rawDay is Map) {
        for (final entry in rawDay.entries) {
          if (entry.key == 'tip') continue;
          final label = _mealLabel(entry.key.toString());
          final meal = entry.value;

          if (meal is Map) {
            final description =
                _stringValue(meal['meal']) ?? 'Refeicao planejada';
            final calories = _intValue(meal['calories']);
            final protein = _intValue(meal['protein_g']);
            if (calories != null) totalCalories += calories;
            meals.add(
              [
                '$label - $description',
                if (calories != null) '$calories kcal',
                if (protein != null) '${protein}g proteina',
              ].join(' | '),
            );
          } else if (meal is String) {
            meals.add('$label - $meal');
          }
        }
      }

      plans[day] = DietDayPlan(
        day: day,
        title: 'Dieta de ${day.label.toLowerCase()}',
        targetCalories: totalCalories > 0 ? totalCalories : 2200,
        meals: meals.isEmpty ? ['Plano indisponivel para este dia'] : meals,
        notes: weeklyTip ?? 'Priorize proteina, hidratacao e consistencia.',
      );
    }

    return plans;
  }

  static Map<String, dynamic> _decodeJsonObject(String rawValue) {
    final trimmed = rawValue.trim();
    final fencedMatch = RegExp(
      r'```(?:json)?\s*([\s\S]*?)\s*```',
      caseSensitive: false,
    ).firstMatch(trimmed);
    final jsonText = fencedMatch?.group(1) ?? _extractJsonBlock(trimmed);
    final decoded = jsonDecode(jsonText);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return decoded.cast<String, dynamic>();
    throw const FormatException('Resposta da IA nao veio como objeto JSON.');
  }

  static String _extractJsonBlock(String value) {
    final start = value.indexOf('{');
    final end = value.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) {
      throw const FormatException('Resposta da IA nao contem JSON valido.');
    }
    return value.substring(start, end + 1);
  }

  static String _jsonKeyForDay(FitDay day) => switch (day) {
    FitDay.monday => 'segunda',
    FitDay.tuesday => 'terca',
    FitDay.wednesday => 'quarta',
    FitDay.thursday => 'quinta',
    FitDay.friday => 'sexta',
    FitDay.saturday => 'sabado',
    FitDay.sunday => 'domingo',
  };

  static String _mealLabel(String key) => switch (key.toLowerCase()) {
    'cafe' || 'cafe_da_manha' || 'café' => 'Cafe',
    'almoco' || 'almoço' => 'Almoco',
    'lanche' => 'Lanche',
    'jantar' => 'Jantar',
    _ => key,
  };

  static String? _stringValue(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static int? _intValue(Object? value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static String? _firstString(Object? value) {
    if (value is! List || value.isEmpty) return null;
    return _stringValue(value.first);
  }

  static FitDay? _fitDayFromLabel(String? label) {
    if (label == null) return null;
    final normalized = label
        .toLowerCase()
        .replaceAll('ç', 'c')
        .replaceAll('á', 'a')
        .replaceAll('ã', 'a')
        .replaceAll('é', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u');
    if (normalized.contains('segunda')) return FitDay.monday;
    if (normalized.contains('terca')) return FitDay.tuesday;
    if (normalized.contains('quarta')) return FitDay.wednesday;
    if (normalized.contains('quinta')) return FitDay.thursday;
    if (normalized.contains('sexta')) return FitDay.friday;
    if (normalized.contains('sabado')) return FitDay.saturday;
    if (normalized.contains('domingo')) return FitDay.sunday;
    return null;
  }
}
