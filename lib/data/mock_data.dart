import '../models/chat_message.dart';
import '../models/daily_summary.dart';
import '../models/meal_plan.dart';
import '../models/user_profile.dart';
import '../models/workout_exercise.dart';

class MockData {
  static final user = UserProfile(
    name: 'Rafael',
    weightKg: 84,
    heightCm: 178,
    biotype: 'Mesomorfo',
    goal: 'Hipertrofia',
    medicalRestrictions: 'Leve sensibilidade no ombro direito',
    preferredDivision: 'ABCDE',
  );

  static final summary = DailySummary(
    readinessScore: 84,
    dailyFocus: 'Peito, triceps e core',
    caloriesTarget: 2450,
    waterIntakeLiters: 2.6,
    coachInsight:
        'Seu sono veio melhor. Hoje da para manter intensidade moderada e preservar o ombro.',
  );

  static final chatMessages = <ChatMessage>[
    ChatMessage.agent(
      'Bom te ver de novo. Como seu corpo respondeu ao treino de ontem?',
      '20:14',
    ),
    ChatMessage.user(
      'Acordei cansado e senti um pouco o ombro direito.',
      '20:15',
    ),
    ChatMessage.agent(
      'Entendido. Vou reduzir a carga nos presses, priorizar controle e manter estimulo sem irritar a articulacao.',
      '20:15',
    ),
  ];

  static final workout = <WorkoutExercise>[
    WorkoutExercise(
      name: 'Supino Reto com Halteres',
      muscleGroup: 'Peito',
      sets: 3,
      reps: 12,
      suggestedLoad: 'Moderada',
      tip: 'Cotovelos levemente fechados para proteger o ombro.',
      equipment: 'Halteres',
    ),
    WorkoutExercise(
      name: 'Crucifixo Maquina',
      muscleGroup: 'Peito',
      sets: 3,
      reps: 15,
      suggestedLoad: 'Leve a moderada',
      tip: 'Segura 1 segundo na contracao para gerar mais estimulo.',
      equipment: 'Peck deck',
    ),
    WorkoutExercise(
      name: 'Triceps Corda',
      muscleGroup: 'Triceps',
      sets: 4,
      reps: 12,
      suggestedLoad: 'Moderada',
      tip: 'Evite balancar o tronco. Movimento limpo.',
      equipment: 'Polia',
    ),
    WorkoutExercise(
      name: 'Prancha com Alcance',
      muscleGroup: 'Core',
      sets: 3,
      reps: 10,
      suggestedLoad: 'Peso corporal',
      tip: 'Quadril firme. Menos velocidade, mais controle.',
      equipment: 'Colchonete',
    ),
  ];

  static final meals = <MealPlan>[
    MealPlan(
      title: 'Cafe da manha',
      calories: 520,
      timing: '07:30',
      foods: const ['Ovos mexidos', 'Aveia com banana', 'Cafe sem acucar'],
      macroFocus: 'Proteina + energia limpa',
    ),
    MealPlan(
      title: 'Almoco',
      calories: 760,
      timing: '12:30',
      foods: const ['Arroz integral', 'Frango grelhado', 'Legumes assados'],
      macroFocus: 'Proteina + carbo de suporte',
    ),
    MealPlan(
      title: 'Pre-treino',
      calories: 340,
      timing: '17:00',
      foods: const ['Iogurte', 'Mel', 'Fruta vermelha'],
      macroFocus: 'Energia rapida sem pesar',
    ),
    MealPlan(
      title: 'Jantar',
      calories: 610,
      timing: '20:30',
      foods: const ['Tilapia', 'Batata doce', 'Salada verde'],
      macroFocus: 'Recuperacao muscular',
    ),
  ];

  static const sessionHistory = <String>[
    '02 abr - treino ajustado por fadiga geral',
    '31 mar - foco em pernas com RPE 8',
    '28 mar - mobilidade de ombro + peito',
  ];
}
