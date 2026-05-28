import 'package:fit_agent/state/app_state.dart';
import 'package:fit_agent/models/fit_day.dart';
import 'package:fit_agent/models/rank_tier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('check-in ajusta pontuacao e respeita cooldown', () {
    final state = AppState();
    final initialWeekly = state.weeklyPoints;
    final initialLifetime = state.lifetimePoints;

    state.toggleWaterChecked(state.today);

    expect(state.weeklyPoints, initialWeekly + 1);
    expect(state.lifetimePoints, initialLifetime + 1);
    expect(state.checkinFor(state.today).waterChecked, isTrue);

    state.toggleWaterChecked(state.today);

    expect(state.weeklyPoints, initialWeekly + 1);
    expect(state.lifetimePoints, initialLifetime + 1);
    expect(state.checkinFor(state.today).waterChecked, isTrue);
  });

  test('treino concluido volta a poder alternar depois do cooldown', () {
    final state = AppState();
    final today = state.today;
    final initialWeekly = state.weeklyPoints;
    final initialLifetime = state.lifetimePoints;

    state.toggleWorkoutCompleted(today);

    expect(state.workoutFor(today).completed, isTrue);
    expect(state.weeklyPoints, initialWeekly + 1);
    expect(state.lifetimePoints, initialLifetime + 1);

    state.toggleWorkoutCompleted(today);

    expect(state.workoutFor(today).completed, isTrue);
    expect(state.weeklyPoints, initialWeekly + 1);
    expect(state.lifetimePoints, initialLifetime + 1);

    state.updateWorkoutPlan(
      today,
      state.workoutFor(today).copyWith(
            completed: true,
            completedAt:
                DateTime.now().subtract(AppState.completionCooldown + const Duration(minutes: 1)),
          ),
    );

    state.toggleWorkoutCompleted(today);

    expect(state.workoutFor(today).completed, isFalse);
    expect(state.workoutFor(today).completedAt, isNull);
    expect(state.weeklyPoints, initialWeekly);
    expect(state.lifetimePoints, initialLifetime);
  });

  test('dieta concluida volta a poder alternar depois do cooldown', () {
    final state = AppState();
    final today = state.today;
    final initialWeekly = state.weeklyPoints;
    final initialLifetime = state.lifetimePoints;

    state.toggleDietCompleted(today);

    expect(state.dietFor(today).completed, isTrue);
    expect(state.weeklyPoints, initialWeekly + 1);
    expect(state.lifetimePoints, initialLifetime + 1);

    state.updateDietPlan(
      today,
      state.dietFor(today).copyWith(
            completed: true,
            completedAt:
                DateTime.now().subtract(AppState.completionCooldown + const Duration(minutes: 1)),
          ),
    );

    state.toggleDietCompleted(today);

    expect(state.dietFor(today).completed, isFalse);
    expect(state.dietFor(today).completedAt, isNull);
    expect(state.weeklyPoints, initialWeekly);
    expect(state.lifetimePoints, initialLifetime);
  });

  test('resetWeeklyPoints zera somente pontuacao semanal', () async {
    final state = AppState();

    state.toggleWaterChecked(state.today);
    final lifetimeAfterPoint = state.lifetimePoints;

    await state.resetWeeklyPoints();

    expect(state.weeklyPoints, 0);
    expect(state.lifetimePoints, lifetimeAfterPoint);
  });

  test('agua e sono podem ser registrados por dia da semana', () {
    final state = AppState();

    for (final day in FitDay.values) {
      final water = 1.5 + day.index * 0.5;
      final sleep = 6.0 + day.index * 0.25;

      state.updateWater(day, water);
      state.updateSleep(day, sleep);

      expect(state.checkinFor(day).waterLiters, water);
      expect(state.checkinFor(day).sleepHours, sleep);
    }
  });

  test('ranking maximo libera Monge dos Treino', () {
    expect(RankTier.fromPoints(180), RankTier.trainingMonk);
    expect(RankTier.fromPoints(250).label, 'Monge dos Treino');
  });
}
