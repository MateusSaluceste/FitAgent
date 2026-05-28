import 'package:fit_agent/core/widgets/completion_cooldown.dart';
import 'package:fit_agent/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('completionRemaining zera depois do cooldown', () {
    final completedAt = DateTime.now().subtract(
      AppState.completionCooldown + const Duration(seconds: 1),
    );

    expect(completionRemaining(completedAt), Duration.zero);
  });

  testWidgets('CompletionCooldownButton bloqueia e libera pelo tempo', (
    tester,
  ) async {
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CompletionCooldownButton(
            completed: true,
            completedAt: DateTime.now(),
            onConfirm: () => taps++,
          ),
        ),
      ),
    );

    expect(find.textContaining('h'), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    expect(taps, 0);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CompletionCooldownButton(
            completed: true,
            completedAt: DateTime.now().subtract(
              AppState.completionCooldown + const Duration(minutes: 1),
            ),
            onConfirm: () => taps++,
          ),
        ),
      ),
    );

    expect(find.text('Meta batida'), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    expect(taps, 1);
  });
}
