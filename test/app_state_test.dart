import 'package:fit_agent/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('toggle de check-in ajusta pontuacao semanal e total', () {
    final state = AppState();
    final initialWeekly = state.weeklyPoints;
    final initialLifetime = state.lifetimePoints;

    state.toggleWaterChecked(state.today);

    expect(state.weeklyPoints, initialWeekly + 1);
    expect(state.lifetimePoints, initialLifetime + 1);
    expect(state.checkinFor(state.today).waterChecked, isTrue);

    state.toggleWaterChecked(state.today);

    expect(state.weeklyPoints, initialWeekly);
    expect(state.lifetimePoints, initialLifetime);
    expect(state.checkinFor(state.today).waterChecked, isFalse);
  });

  test('resetWeeklyPoints zera somente pontuacao semanal', () async {
    final state = AppState();

    state.toggleWaterChecked(state.today);
    final lifetimeAfterPoint = state.lifetimePoints;

    await state.resetWeeklyPoints();

    expect(state.weeklyPoints, 0);
    expect(state.lifetimePoints, lifetimeAfterPoint);
  });
}
