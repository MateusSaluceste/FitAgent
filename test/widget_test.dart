import 'package:fit_agent/features/auth/presentation/auth_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Sem configuração do Supabase, exibe MissingConfigScreen',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: AuthGate(),
        ),
      );

      await tester.pump();

      expect(find.byType(AuthGate), findsOneWidget);
      expect(find.text('Supabase nao configurado'), findsOneWidget);
    },
  );
}
