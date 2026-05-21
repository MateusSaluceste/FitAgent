import {
  Injectable,
  InternalServerErrorException,
  Logger,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  GenerativeModel,
  GoogleGenerativeAI,
  HarmBlockThreshold,
  HarmCategory,
  Part,
} from '@google/generative-ai';

import { VectorSearchService } from '../common/vector-search.service';
import { EmbeddingService } from '../common/embedding.service';
import { CalorieEstimateRequestDto } from './dto/calorie-estimate-request.dto';
import { ChatRequestDto } from './dto/chat-request.dto';
import { RecoveryCheckRequestDto } from './dto/recovery-check-request.dto';

@Injectable()
export class CoachService {
  private readonly logger = new Logger(CoachService.name);
  private readonly model?: GenerativeModel;
  private readonly modelName: string;

  constructor(
    private readonly configService: ConfigService,
    private readonly vectorSearchService: VectorSearchService,
    private readonly embeddingService: EmbeddingService,
  ) {
    const apiKey = this.configService.get<string>('GEMINI_API_KEY');
    this.modelName =
      this.configService.get<string>('GEMINI_MODEL') ?? 'gemini-2.5-flash';

    const looksLikePlaceholder =
      !apiKey ||
      apiKey === 'sua_chave_aqui' ||
      apiKey.startsWith('your_') ||
      apiKey.length < 20;

    if (looksLikePlaceholder) {
      this.model = undefined;
      return;
    }

    const client = new GoogleGenerativeAI(apiKey);
    this.model = client.getGenerativeModel({
      model: this.modelName,
      safetySettings: [
        {
          category: HarmCategory.HARM_CATEGORY_HARASSMENT,
          threshold: HarmBlockThreshold.BLOCK_ONLY_HIGH,
        },
        {
          category: HarmCategory.HARM_CATEGORY_HATE_SPEECH,
          threshold: HarmBlockThreshold.BLOCK_ONLY_HIGH,
        },
        {
          category: HarmCategory.HARM_CATEGORY_SEXUALLY_EXPLICIT,
          threshold: HarmBlockThreshold.BLOCK_ONLY_HIGH,
        },
        {
          category: HarmCategory.HARM_CATEGORY_DANGEROUS_CONTENT,
          threshold: HarmBlockThreshold.BLOCK_ONLY_HIGH,
        },
      ],
    });
  }

  async generateChatReply(body: ChatRequestDto, userId?: string) {
    this.logger.debug(`generateChatReply user=${userId ?? 'anon'}`);
    const medicalSafety = this.medicalSafetyInstruction(body.message);
    const historyText = (body.history ?? [])
      .map(
        (item) => `${item.role === 'user' ? 'Usuario' : 'Coach'}: ${item.text}`,
      )
      .join('\n');

    const prompt = `
Voce e um personal trainer e nutricionista especialista chamado FitAgent.
Responda em portugues brasileiro de forma motivadora, direta, segura e personalizada.
Nunca substitua um medico. Se houver sinais de risco relevante, recomende avaliacao profissional.
REGRA ABSOLUTA DE SEGURANCA:
- Se o usuario falar de dor, lesao, doenca, incapacidade corporal, remedios, sintomas ou pedir ajuda medica, diga claramente para procurar um medico.
- Nao diagnostique, nao prescreva tratamento, nao diga que e seguro continuar treinando.
- Para ajustes de treino com limitacao fisica, recomende tambem acompanhamento de personal trainer/profissional de educacao fisica.
${medicalSafety}

Historico da conversa:
${historyText || 'Sem historico recente.'}

Usuario: ${body.message}
Coach:`.trim();

    return this.generate(prompt);
  }

  async generateDietPlan(preferences?: string, userId?: string) {
    this.logger.debug(`generateDietPlan user=${userId ?? 'anon'}`);
    return this.generateDiet(
      { goal: preferences?.trim() || 'manutencao' },
      preferences?.trim() || 'Dieta equilibrada com boa aderencia.',
    );
  }

  async generateDiet(userProfile: any, userMessage: string): Promise<string> {
    const medicalSafety = this.medicalSafetyInstruction(userMessage);
    const queryText = `${userMessage} objetivo alimentar: ${
      userProfile.goal ?? ''
    } calorias: ${userProfile.daily_calories ?? ''}`;
    const embedding = await this.embeddingService.generateEmbedding(queryText);
    const objective = this.detectObjective(userProfile.goal);

    const [cafeManha, almoco, lanchePreTreino, posTreino, jantar, ceia] =
      await Promise.all([
        this.vectorSearchService.searchMeals(
          embedding,
          'cafe_manha',
          objective,
          3,
        ),
        this.vectorSearchService.searchMeals(embedding, 'almoco', objective, 3),
        this.vectorSearchService.searchMeals(
          embedding,
          'pre_treino',
          objective,
          2,
        ),
        this.vectorSearchService.searchMeals(
          embedding,
          'pos_treino',
          objective,
          2,
        ),
        this.vectorSearchService.searchMeals(embedding, 'jantar', objective, 3),
        this.vectorSearchService.searchMeals(embedding, 'ceia', objective, 2),
      ]);

    const formatMeal = (meal: {
      name: string;
      macros_approx?: string;
      calories_approx?: number;
    }) =>
      `${meal.name} (${meal.macros_approx ?? 'macros a ajustar'}, ~${
        meal.calories_approx ?? '?'
      }kcal)`;

    const mealContext = [
      `CAFE DA MANHA: ${cafeManha.map(formatMeal).join(' | ')}`,
      `ALMOCO: ${almoco.map(formatMeal).join(' | ')}`,
      `PRE-TREINO: ${lanchePreTreino.map(formatMeal).join(' | ')}`,
      `POS-TREINO: ${posTreino.map(formatMeal).join(' | ')}`,
      `JANTAR: ${jantar.map(formatMeal).join(' | ')}`,
      `CEIA: ${ceia.map(formatMeal).join(' | ')}`,
    ].join('\n');

    const prompt = `
Voce e um nutricionista esportivo especializado em performance e composicao corporal.
Monte um plano alimentar completo usando as opcoes abaixo como base.
Se o usuario mencionar doenca, dor, sintomas, remedios, transtorno alimentar ou pedido medico, inclua uma dica obrigatoria para buscar medico/nutricionista habilitado e nao trate isso como diagnostico.
${medicalSafety}

PERFIL DO USUARIO:
- Objetivo: ${userProfile.goal ?? 'nao informado'}
- Peso: ${userProfile.weight ?? userProfile.weightKg ?? '?'}kg | Altura: ${
      userProfile.height ?? userProfile.heightCm ?? '?'
    }cm
- Meta calorica: ${userProfile.daily_calories ?? 'calcular automaticamente'}

OPCOES DE REFEICOES (do banco vetorial):
${mealContext || 'Nenhuma refeicao encontrada no banco vetorial.'}

MENSAGEM DO USUARIO: "${userMessage}"

Responda SOMENTE com um JSON valido no seguinte formato:
{
  "days": [
    {
      "day": "Segunda-feira",
      "meals": [
        {
          "time": "07:00",
          "name": "Cafe da manha",
          "foods": ["Panqueca de aveia", "1 banana"],
          "macros": "20g proteina, 55g carboidrato, 10g gordura",
          "calories": 380
        }
      ],
      "total_calories": 2400,
      "total_protein": 180
    }
  ],
  "hydration_liters": 3.0,
  "tips": ["dica 1", "dica 2"]
}`.trim();

    return this.generate(prompt);
  }

  async generateWorkoutPlan(preferences?: string, userId?: string) {
    this.logger.debug(`generateWorkoutPlan user=${userId ?? 'anon'}`);
    return this.generateWorkout(
      { goal: preferences?.trim() || 'hipertrofia' },
      preferences?.trim() || 'Treino de hipertrofia equilibrado e seguro.',
    );
  }

  async generateWorkout(
    userProfile: any,
    userMessage: string,
  ): Promise<string> {
    const medicalSafety = this.medicalSafetyInstruction(userMessage);
    const queryText = `${userMessage} objetivo: ${
      userProfile.goal ?? ''
    } nivel: ${userProfile.level ?? ''} divisao: ${
      userProfile.preferred_division ?? userProfile.preferredDivision ?? ''
    }`;
    const embedding = await this.embeddingService.generateEmbedding(queryText);
    const division = this.detectDivision(userMessage, userProfile);

    const relevantExercises = division
      ? await this.vectorSearchService.searchExercisesByDivision(
          embedding,
          division,
          10,
        )
      : await this.vectorSearchService.searchExercises(embedding, 10);

    const exercisesContext =
      relevantExercises.length > 0
        ? relevantExercises
            .map((exercise) => {
              const muscles = exercise.muscles ?? exercise.muscle_groups ?? [];
              return `- ${exercise.name}: ${exercise.description} | ${
                exercise.sets_recommended ?? '3'
              } series x ${
                exercise.reps_recommended ?? '10-12'
              } reps | descanso: ${
                exercise.rest_seconds ?? 60
              }s | musculos: ${muscles.join(', ')}`;
            })
            .join('\n')
        : 'Nenhum exercicio encontrado no banco vetorial.';

    const prompt = `
Voce e um coach de fitness profissional e personal trainer experiente.
Use APENAS os exercicios da lista abaixo para montar o treino.
Adapte series, repeticoes e descanso ao nivel e objetivo do usuario.
Se houver dor, lesao, doenca, incapacidade corporal ou pedido medico, oriente procurar medico antes de treinar e acompanhamento de personal trainer/profissional de educacao fisica. Nao diagnostique e nao prometa seguranca.
${medicalSafety}

PERFIL DO USUARIO:
- Objetivo: ${userProfile.goal ?? 'nao informado'}
- Nivel: ${userProfile.level ?? 'iniciante'}
- Peso: ${userProfile.weight ?? userProfile.weightKg ?? '?'}kg | Altura: ${
      userProfile.height ?? userProfile.heightCm ?? '?'
    }cm
- Divisao preferida: ${
      userProfile.preferred_division ??
      userProfile.preferredDivision ??
      'nao definida'
    }

EXERCICIOS DISPONIVEIS (do banco vetorial):
${exercisesContext}

MENSAGEM DO USUARIO: "${userMessage}"

Responda SOMENTE com um JSON valido no seguinte formato:
{
  "days": [
    {
      "day": "Segunda-feira",
      "muscle_group": "Triceps e Biceps",
      "exercises": [
        {
          "name": "nome do exercicio",
          "sets": 4,
          "reps": "8-10",
          "rest_seconds": 90,
          "notes": "dica de execucao"
        }
      ]
    }
  ],
  "tips": ["dica 1", "dica 2"],
  "weekly_notes": "observacao geral sobre o treino"
}`.trim();

    return this.generate(prompt);
  }

  async generateRecoveryCheck(body: RecoveryCheckRequestDto, userId?: string) {
    this.logger.debug(`generateRecoveryCheck user=${userId ?? 'anon'}`);
    const waterGlasses = Math.round(body.waterLiters * 4);
    const prompt = `
Voce e um coach de bem-estar. Analise os dados de recuperacao do usuario e de recomendacoes em portugues.
Se houver queixa de dor, sintomas, doenca ou pedido medico, oriente procurar um medico. Nao diagnostique nem prescreva tratamento.

Perfil informado:
${body.profileSummary}

Dados de hoje:
- Sono: ${body.sleepHours} horas
- Agua: ${waterGlasses} copos aproximados (${body.waterLiters} litros)

De uma analise curta (3-4 frases) sobre a qualidade da recuperacao e 2 sugestoes praticas para hoje.
Seja direto, motivador e empatico.`.trim();

    return this.generate(prompt);
  }

  async estimateCalories(body: CalorieEstimateRequestDto, userId?: string) {
    this.logger.debug(`estimateCalories user=${userId ?? 'anon'}`);
    const prompt = `
Voce e um nutricionista. Estime as calorias e macros da refeicao descrita/mostrada.
Se a descricao mencionar doenca, sintomas, remedios, alergias graves ou condicao medica, recomende procurar medico/nutricionista habilitado e nao prescreva tratamento.
Descricao: ${body.description?.trim() || 'Sem descricao adicional.'}
${body.imageBase64 ? '(Analise tambem a imagem fornecida)' : ''}

Responda em JSON:
{
  "total_calories": 500,
  "protein_g": 30,
  "carbs_g": 40,
  "fat_g": 15,
  "breakdown": [
    {"item": "frango grelhado", "quantity": "150g", "calories": 250}
  ],
  "tip": "dica nutricional rapida"
}`.trim();

    if (body.imageBase64) {
      const parts: Part[] = [
        {
          inlineData: {
            mimeType: body.mimeType || 'image/jpeg',
            data: body.imageBase64,
          },
        },
        { text: prompt },
      ];
      return this.generate(parts);
    }

    return this.generate(prompt);
  }

  private async generate(input: string | Part[]) {
    const model = this.requireModel();

    try {
      const result = await model.generateContent(input);
      const text = result.response.text();
      if (!text || text.trim().length === 0) {
        throw new Error('Gemini retornou resposta vazia.');
      }
      return text.trim();
    } catch (error) {
      throw new InternalServerErrorException(
        `Falha ao gerar resposta da IA: ${
          error instanceof Error ? error.message : 'erro desconhecido'
        }`,
      );
    }
  }

  private detectDivision(message: string, profile: any): string | null {
    const msg = this.normalize(message);
    if (
      msg.includes('braco') ||
      msg.includes('biceps') ||
      msg.includes('triceps')
    )
      return 'ABCDE-A';
    if (msg.includes('perna') || msg.includes('quadriceps')) return 'ABCDE-B';
    if (
      msg.includes('ombro') ||
      msg.includes('deltoide') ||
      msg.includes('abdomen')
    )
      return 'ABCDE-C';
    if (
      msg.includes('costas') ||
      msg.includes('latissimo') ||
      msg.includes('remada')
    )
      return 'ABCDE-D';
    if (
      msg.includes('peito') ||
      msg.includes('supino') ||
      msg.includes('peitoral')
    )
      return 'ABCDE-E';
    if (
      msg.includes('gluteo') ||
      msg.includes('hip thrust') ||
      msg.includes('feminino')
    )
      return 'FEMININO';
    if (
      msg.includes('hiit') ||
      msg.includes('emagrecimento') ||
      msg.includes('cardio') ||
      msg.includes('emagrecer')
    )
      return 'HIIT';
    if (
      msg.includes('recuperacao') ||
      msg.includes('mobilidade') ||
      msg.includes('descanso')
    )
      return 'RECUPERACAO';
    return this.normalizePreferredDivision(
      profile?.preferred_division ?? profile?.preferredDivision ?? null,
    );
  }

  private medicalSafetyInstruction(message?: string): string {
    if (!message || !this.hasMedicalConcern(message)) return '';
    return [
      'ALERTA OBRIGATORIO PARA ESTA RESPOSTA:',
      'O usuario mencionou dor, doenca, sintoma ou limitacao. Comece orientando que ele procure um medico para avaliacao antes de seguir qualquer treino/dieta. Se envolver treino, recomende tambem personal trainer/profissional de educacao fisica. Nao de diagnostico nem tratamento.',
    ].join('\n');
  }

  private hasMedicalConcern(message: string): boolean {
    const value = this.normalize(message);
    return [
      'dor',
      'doenca',
      'lesao',
      'machuc',
      'incapacidade',
      'medico',
      'remedio',
      'medicamento',
      'sintoma',
      'tontura',
      'febre',
      'pressao',
      'diabetes',
      'coluna',
      'joelho',
      'ombro',
      'lombar',
      'cardiaco',
      'coracao',
      'ansiedade',
      'depressao',
    ].some((term) => value.includes(term));
  }

  private detectObjective(goal?: string): string {
    if (!goal) return 'manutencao';
    const value = this.normalize(goal);
    if (
      value.includes('emagrec') ||
      value.includes('perder') ||
      value.includes('definicao') ||
      value.includes('cutting')
    ) {
      return 'emagrecimento';
    }
    if (
      value.includes('massa') ||
      value.includes('hipertrofia') ||
      value.includes('ganhar') ||
      value.includes('bulking')
    ) {
      return 'hipertrofia';
    }
    if (value.includes('recuper')) return 'recuperacao';
    return 'manutencao';
  }

  private normalizePreferredDivision(value?: string | null): string | null {
    if (!value) return null;
    const normalized = value.toUpperCase();
    if (normalized.startsWith('ABCDE-')) return normalized;
    if (['FEMININO', 'HIIT', 'RECUPERACAO'].includes(normalized)) {
      return normalized;
    }
    return null;
  }

  private normalize(value: string): string {
    return value
      .toLowerCase()
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '');
  }

  private mapGoalToDifficulty(goalOrRequest?: string): string | undefined {
    const value = goalOrRequest?.toLowerCase() ?? '';
    if (value.includes('iniciante') || value.includes('leve')) {
      return 'iniciante';
    }
    if (value.includes('avancado') || value.includes('avançado')) {
      return 'avançado';
    }
    if (value.includes('condicionamento') || value.includes('saude')) {
      return 'iniciante';
    }
    if (value.includes('perda') || value.includes('emagrec')) {
      return 'intermediário';
    }
    if (value.includes('ganho') || value.includes('hipertrofia')) {
      return 'intermediário';
    }
    return undefined;
  }

  private inferExerciseCategory(request: string): string | undefined {
    const value = request.toLowerCase();
    if (value.includes('cardio') || value.includes('corrida')) return 'cardio';
    if (value.includes('hiit') || value.includes('tabata')) return 'hiit';
    if (value.includes('mobilidade') || value.includes('alongamento')) {
      return 'mobilidade';
    }
    // Do not filter strength categories here because the stored value contains
    // an accent ("força"). Muscle and difficulty filters already narrow it down.
    return undefined;
  }

  private inferMuscleGroups(request: string): string[] {
    const value = request.toLowerCase();
    const groups: string[] = [];
    if (value.includes('peito') || value.includes('supino'))
      groups.push('peito');
    if (value.includes('costas') || value.includes('remada'))
      groups.push('costas');
    if (value.includes('perna') || value.includes('agachamento')) {
      groups.push('quadríceps', 'glúteos', 'isquiotibiais');
    }
    if (value.includes('ombro') || value.includes('delto'))
      groups.push('deltóide');
    if (value.includes('core') || value.includes('abd')) {
      groups.push('core', 'reto abdominal');
    }
    if (value.includes('biceps') || value.includes('bíceps'))
      groups.push('bíceps');
    if (value.includes('triceps') || value.includes('tríceps'))
      groups.push('tríceps');
    return groups;
  }

  private requireModel(): GenerativeModel {
    if (!this.model) {
      throw new InternalServerErrorException(
        'GEMINI_API_KEY nao configurada no backend. Pegue gratis em https://aistudio.google.com/apikey',
      );
    }
    return this.model;
  }
}
