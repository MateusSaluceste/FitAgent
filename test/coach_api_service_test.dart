import 'package:fit_agent/core/services/coach_api_service.dart';
import 'package:fit_agent/models/fit_day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseWorkoutPlan converte JSON da IA em plano editavel', () {
    final plans = CoachApiService.parseWorkoutPlan('''
```json
{
  "segunda": [
    {
      "exercise": "Flexao de Braco",
      "sets": 3,
      "reps": "10-12",
      "rest_seconds": 60,
      "notes": "Controle a descida"
    }
  ],
  "tip": "Boa semana"
}
```
''');

    expect(plans[FitDay.monday]!.exercises.first, contains('Flexao de Braco'));
    expect(plans[FitDay.monday]!.notes, 'Controle a descida');
    expect(plans[FitDay.tuesday]!.notes, 'Boa semana');
  });

  test('parseDietPlan soma calorias e formata refeicoes', () {
    final plans = CoachApiService.parseDietPlan('''
{
  "segunda": {
    "cafe": {"meal": "Ovos e fruta", "calories": 400, "protein_g": 25},
    "almoco": {"meal": "Frango e arroz", "calories": 650, "protein_g": 45}
  },
  "tip": "Hidrate-se"
}
''');

    expect(plans[FitDay.monday]!.targetCalories, 1050);
    expect(plans[FitDay.monday]!.meals.first, contains('Ovos e fruta'));
    expect(plans[FitDay.monday]!.notes, 'Hidrate-se');
  });
}
