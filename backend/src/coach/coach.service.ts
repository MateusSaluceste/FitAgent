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
import { createClient, SupabaseClient } from '@supabase/supabase-js';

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
  private readonly openRouterApiKey?: string;
  private readonly openRouterModel: string;
  private readonly supabase?: SupabaseClient;

  constructor(
    private readonly configService: ConfigService,
    private readonly vectorSearchService: VectorSearchService,
    private readonly embeddingService: EmbeddingService,
  ) {
    const apiKey = this.configService.get<string>('GEMINI_API_KEY');
    const openRouterApiKey =
      this.configService.get<string>('OPENROUTER_API_KEY');
    const supabaseUrl = this.configService.get<string>('SUPABASE_URL');
    const serviceRoleKey = this.configService.get<string>(
      'SUPABASE_SERVICE_ROLE_KEY',
    );
    this.modelName =
      this.configService.get<string>('GEMINI_MODEL') ?? 'gemini-2.5-flash';
    this.openRouterApiKey =
      openRouterApiKey &&
      !openRouterApiKey.startsWith('your_') &&
      openRouterApiKey.length > 20
        ? openRouterApiKey
        : undefined;
    this.openRouterModel =
      this.configService.get<string>('OPENROUTER_MODEL') ??
      'openai/gpt-4o-mini';

    if (supabaseUrl && serviceRoleKey && !serviceRoleKey.startsWith('your_')) {
      this.supabase = createClient(supabaseUrl, serviceRoleKey);
    }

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
    if (this.hasMedicalConcern(body.message)) {
      return this.medicalChatBlock();
    }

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
    const profile = await this.loadUserProfile(userId);
    return this.generateDiet(
      { ...profile, goal: preferences?.trim() || profile.goal || 'manutencao' },
      preferences?.trim() || 'Dieta equilibrada com boa aderencia.',
    );
  }

  async generateDiet(userProfile: any, userMessage: string): Promise<string> {
    if (this.hasMedicalConcern(userMessage)) {
      return this.medicalDietBlock();
    }

    const medicalSafety = this.medicalSafetyInstruction(userMessage);
    const queryText = `${userMessage} objetivo alimentar: ${
      userProfile.goal ?? ''
    } calorias: ${userProfile.daily_calories ?? ''}`;
    const embedding = await this.embeddingService.generateEmbedding(queryText);
    const objective = this.detectObjective(userProfile.goal);
    const bodyType = this.detectBodyType(userProfile);

    const [cafeManha, almoco, lanchePreTreino, posTreino, jantar, ceia] =
      await Promise.all([
        this.vectorSearchService.searchMeals(
          embedding,
          'cafe_manha',
          objective,
          3,
          bodyType,
        ),
        this.vectorSearchService.searchMeals(
          embedding,
          'almoco',
          objective,
          3,
          bodyType,
        ),
        this.vectorSearchService.searchMeals(
          embedding,
          'pre_treino',
          objective,
          2,
          bodyType,
        ),
        this.vectorSearchService.searchMeals(
          embedding,
          'pos_treino',
          objective,
          2,
          bodyType,
        ),
        this.vectorSearchService.searchMeals(
          embedding,
          'jantar',
          objective,
          3,
          bodyType,
        ),
        this.vectorSearchService.searchMeals(
          embedding,
          'ceia',
          objective,
          2,
          bodyType,
        ),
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
- Biotipo: ${bodyType ?? userProfile.body_type ?? userProfile.biotype ?? 'nao informado'}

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
    const profile = await this.loadUserProfile(userId);
    return this.generateWorkout(
      { ...profile, goal: preferences?.trim() || profile.goal || 'hipertrofia' },
      preferences?.trim() || 'Treino de hipertrofia equilibrado e seguro.',
    );
  }

  async generateWorkout(
    userProfile: any,
    userMessage: string,
  ): Promise<string> {
    if (this.hasMedicalConcern(userMessage)) {
      return this.medicalWorkoutBlock();
    }

    const medicalSafety = this.medicalSafetyInstruction(userMessage);
    const methodology = this.detectMethodology(userMessage, userProfile);
    const bodyType = this.detectBodyType(userProfile);
    const queryText = `${userMessage} objetivo: ${
      userProfile.goal ?? ''
    } nivel: ${userProfile.level ?? ''} divisao: ${
      userProfile.preferred_division ?? userProfile.preferredDivision ?? ''
    } metodologia: ${methodology ?? ''} biotipo: ${bodyType ?? ''}`;
    const embedding = await this.embeddingService.generateEmbedding(queryText);
    const division = this.detectDivision(userMessage, userProfile, methodology);

    const relevantExercises = await this.vectorSearchService.searchExercises(
      embedding,
      {
        division,
        methodology,
        bodyType,
      },
      10,
    );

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
- Metodologia preferida/detectada: ${methodology ?? userProfile.preferred_methodology ?? userProfile.preferredMethodology ?? 'sem preferencia'}
- Biotipo: ${bodyType ?? userProfile.body_type ?? userProfile.biotype ?? 'nao informado'}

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
    if (this.hasMedicalConcern(body.profileSummary)) {
      return this.medicalChatBlock();
    }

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
    if (this.hasMedicalConcern(body.description ?? '')) {
      return JSON.stringify({
        total_calories: 0,
        protein_g: 0,
        carbs_g: 0,
        fat_g: 0,
        breakdown: [],
        tip: 'Voce mencionou uma questao medica, sintoma, medicamento ou condicao de saude. Procure um medico e um nutricionista habilitado antes de tomar decisoes alimentares. O FitAgent nao fornece orientacao medica.',
      });
    }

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
    if (!this.model && !this.openRouterApiKey) {
      throw new InternalServerErrorException(
        'Nenhum provedor de IA configurado. Configure GEMINI_API_KEY ou OPENROUTER_API_KEY no backend.',
      );
    }

    if (this.model) {
      for (let attempt = 1; attempt <= 3; attempt++) {
        try {
          const result = await this.model.generateContent(input);
          const text = result.response.text();
          if (!text || text.trim().length === 0) {
            throw new Error('Gemini retornou resposta vazia.');
          }
          return text.trim();
        } catch (error) {
          if (attempt < 3 && this.isTemporaryAiError(error)) {
            await this.sleep(800 * attempt);
            continue;
          }

          if (this.shouldFallbackToOpenRouter(error, input)) {
            this.logger.warn(
              `Gemini indisponivel, usando OpenRouter fallback: ${this.errorMessage(
                error,
              )}`,
            );
            return this.generateWithOpenRouter(input);
          }

          if (this.isQuotaError(error)) {
            throw new InternalServerErrorException(
              'A IA atingiu o limite temporario de uso. Tente novamente em alguns minutos.',
            );
          }

          throw new InternalServerErrorException(
            `Falha ao gerar resposta da IA: ${
              error instanceof Error ? error.message : 'erro desconhecido'
            }`,
          );
        }
      }
    }

    return this.generateWithOpenRouter(input);
  }

  private async generateWithOpenRouter(input: string | Part[]): Promise<string> {
    if (!this.openRouterApiKey) {
      throw new InternalServerErrorException(
        'A IA atingiu o limite temporario de uso. Configure OPENROUTER_API_KEY para fallback automatico.',
      );
    }

    const prompt = this.promptText(input);
    if (!prompt) {
      throw new InternalServerErrorException(
        'Fallback OpenRouter indisponivel para esta entrada. Tente novamente em alguns minutos.',
      );
    }

    try {
      const response = await fetch('https://openrouter.ai/api/v1/chat/completions', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${this.openRouterApiKey}`,
          'Content-Type': 'application/json',
          'HTTP-Referer': 'http://localhost:8080',
          'X-Title': 'FitAgent',
        },
        body: JSON.stringify({
          model: this.openRouterModel,
          messages: [{ role: 'user', content: prompt }],
          temperature: 0.4,
        }),
      });

      const data = (await response.json()) as {
        choices?: Array<{ message?: { content?: string } }>;
        error?: { message?: string };
      };

      if (!response.ok) {
        throw new Error(data.error?.message ?? `HTTP ${response.status}`);
      }

      const text = data.choices?.[0]?.message?.content?.trim();
      if (!text) throw new Error('OpenRouter retornou resposta vazia.');
      return text;
    } catch (error) {
      throw new InternalServerErrorException(
        `Fallback OpenRouter falhou: ${this.prettyAiError(error)}`,
      );
    }
  }

  private async loadUserProfile(
    userId?: string,
  ): Promise<Record<string, unknown>> {
    if (!userId || !this.supabase) return {};

    try {
      const { data, error } = await this.supabase
        .from('profiles')
        .select(
          'goal, weight_kg, height_cm, biotype, body_type, medical_restrictions, preferred_division, preferred_methodology',
        )
        .eq('id', userId)
        .maybeSingle();

      if (error) throw new Error(error.message);
      if (!data) return {};

      return {
        ...data,
        weight: data.weight_kg,
        height: data.height_cm,
      };
    } catch (error) {
      this.logger.warn(`loadUserProfile: ${this.errorMessage(error)}`);
      return {};
    }
  }

  private detectDivision(
    message: string,
    profile: any,
    methodology?: string | null,
  ): string | null {
    const msg = this.normalize(message);
    if (methodology === 'cariani') {
      if (msg.includes('segunda') || msg.includes('peito')) return 'CARIANI-SEG';
      if (msg.includes('terca') || msg.includes('quadriceps')) {
        return 'CARIANI-TER';
      }
      if (msg.includes('quarta') || msg.includes('costas')) {
        return 'CARIANI-QUA';
      }
      if (
        msg.includes('quinta') ||
        msg.includes('ombro') ||
        msg.includes('posterior')
      ) {
        return 'CARIANI-QUI';
      }
      if (
        msg.includes('sexta') ||
        msg.includes('biceps') ||
        msg.includes('triceps') ||
        msg.includes('panturrilha')
      ) {
        return 'CARIANI-SEX';
      }
    }

    if (methodology === 'muzy') {
      if (msg.includes('peito') || msg.includes('triceps')) {
        return 'MUZY-PEITO-TRI';
      }
      if (msg.includes('costas') || msg.includes('biceps')) {
        return 'MUZY-COSTAS-BI';
      }
      if (msg.includes('perna') || msg.includes('quadriceps')) {
        return 'MUZY-PERNAS';
      }
      if (msg.includes('ombro')) return 'MUZY-OMBROS';
    }

    if (methodology === 'ramon_dino') {
      if (msg.includes('perna') || msg.includes('quadriceps')) {
        return 'RAMON-PERNAS';
      }
      if (msg.includes('costas') || msg.includes('calistenia')) {
        return 'RAMON-COSTAS';
      }
      if (msg.includes('peito') || msg.includes('supino')) return 'RAMON-PEITO';
      if (
        msg.includes('braco') ||
        msg.includes('biceps') ||
        msg.includes('triceps') ||
        msg.includes('drop') ||
        msg.includes('rest-pause')
      ) {
        return 'RAMON-BRACOS';
      }
      if (msg.includes('ombro')) return 'RAMON-OMBROS';
    }

    if (methodology === 'balestrin') {
      if (msg.includes('treino a') || msg.includes('peito')) {
        return 'BALESTRIN-A';
      }
      if (msg.includes('treino b') || msg.includes('perna')) {
        return 'BALESTRIN-B';
      }
      if (msg.includes('treino c') || msg.includes('costas')) {
        return 'BALESTRIN-C';
      }
      if (msg.includes('treino d') || msg.includes('ombro')) {
        return 'BALESTRIN-D';
      }
    }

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

  private detectMethodology(message: string, profile: any): string | null {
    const msg = this.normalize(message);
    if (
      msg.includes('cariani') ||
      msg.includes('curto e intenso') ||
      msg.includes('falha concentrica')
    ) {
      return 'cariani';
    }
    if (
      msg.includes('muzy') ||
      msg.includes('peito e triceps') ||
      msg.includes('costas e biceps') ||
      msg.includes('periodizacao')
    ) {
      return 'muzy';
    }
    if (
      msg.includes('ramon') ||
      msg.includes('classic physique') ||
      msg.includes('drop set') ||
      msg.includes('rest-pause')
    ) {
      return 'ramon_dino';
    }
    if (
      msg.includes('balestrin') ||
      msg.includes('abcd natural') ||
      msg.includes('natural intermediario')
    ) {
      return 'balestrin';
    }

    const preferred =
      profile?.preferred_methodology ?? profile?.preferredMethodology;
    if (typeof preferred !== 'string') return null;
    const value = this.normalize(preferred);
    if (value.includes('cariani')) return 'cariani';
    if (value.includes('muzy')) return 'muzy';
    if (value.includes('ramon')) return 'ramon_dino';
    if (value.includes('balestrin')) return 'balestrin';
    if (value === 'geral' || value.includes('sem preferencia')) return null;
    return preferred;
  }

  private detectBodyType(profile: any): string | null {
    const raw = profile?.body_type ?? profile?.bodyType ?? profile?.biotype;
    if (typeof raw !== 'string') return null;
    const value = this.normalize(raw);
    if (value.includes('ecto')) return 'ectomorfo';
    if (value.includes('endo')) return 'endomorfo';
    if (value.includes('meso')) return 'mesomorfo';
    return null;
  }

  private medicalSafetyInstruction(message?: string): string {
    if (!message || !this.hasMedicalConcern(message)) return '';
    return [
      'ALERTA OBRIGATORIO PARA ESTA RESPOSTA:',
      'O usuario mencionou dor, doenca, sintoma ou limitacao. Comece orientando que ele procure um medico para avaliacao antes de seguir qualquer treino/dieta. Se envolver treino, recomende tambem personal trainer/profissional de educacao fisica. Nao de diagnostico nem tratamento.',
    ].join('\n');
  }

  private medicalChatBlock(): string {
    return [
      'Voce mencionou dor, lesao, doenca, sintoma, medicamento ou outra questao medica.',
      'Por seguranca, o FitAgent nao pode diagnosticar, prescrever tratamento, ajustar remedios, dizer se e seguro treinar ou montar conduta para esse caso.',
      'Procure um medico para uma avaliacao profissional antes de seguir com treino, dieta ou qualquer mudanca de rotina.',
      'Se a situacao envolver treino, depois da liberacao medica procure tambem um profissional de educacao fisica para adaptar os exercicios com seguranca.',
    ].join('\n\n');
  }

  private medicalWorkoutBlock(): string {
    return JSON.stringify({
      days: this.weekdayLabels().map((day) => ({
        day,
        muscle_group: 'Avaliacao medica antes de treinar',
        exercises: [
          {
            name: 'Sem treino prescrito por seguranca',
            sets: 0,
            reps: 'Procure um medico antes de treinar',
            rest_seconds: 0,
            notes:
              'Como voce mencionou dor, lesao, sintoma, doenca ou medicamento, o FitAgent nao pode montar treino. Procure um medico para avaliacao e, depois da liberacao, treine com acompanhamento de profissional de educacao fisica.',
          },
        ],
      })),
      tips: [
        'Procure um medico para avaliacao antes de seguir qualquer treino.',
        'Nao ignore dor, tontura, lesao, sintomas ou efeitos de medicamentos.',
        'Depois da liberacao medica, um profissional de educacao fisica pode adaptar o treino com seguranca.',
      ],
      weekly_notes:
        'Por seguranca, o FitAgent nao prescreve treino quando ha dor, lesao, doenca, sintomas ou uso de medicamentos mencionados.',
    });
  }

  private medicalDietBlock(): string {
    return JSON.stringify({
      days: this.weekdayLabels().map((day) => ({
        day,
        meals: [
          {
            time: '00:00',
            name: 'Avaliacao profissional necessaria',
            foods: [
              'Procure um medico e um nutricionista habilitado antes de seguir dieta ou restricao alimentar.',
            ],
            macros: 'Nao aplicavel sem avaliacao profissional',
            calories: 0,
          },
        ],
        total_calories: 0,
        total_protein: 0,
      })),
      hydration_liters: 0,
      tips: [
        'Procure um medico para avaliacao da condicao mencionada.',
        'Para dieta, procure tambem um nutricionista habilitado.',
        'O FitAgent nao prescreve dieta para doencas, sintomas, medicamentos ou situacoes medicas.',
      ],
    });
  }

  private weekdayLabels(): string[] {
    return [
      'Segunda-feira',
      'Terca-feira',
      'Quarta-feira',
      'Quinta-feira',
      'Sexta-feira',
      'Sabado',
      'Domingo',
    ];
  }

  private hasMedicalConcern(message: string): boolean {
    const value = this.normalize(message);
    return [
      'dor',
      'doenca',
      'diabet',
      'hipertens',
      'lesao',
      'fratura',
      'cirurgia',
      'machuc',
      'incapacidade',
      'medico',
      'remedio',
      'medicamento',
      'anti-inflamatorio',
      'insulina',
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
      'gravidez',
      'gestante',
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

  private errorMessage(error: unknown): string {
    return error instanceof Error ? error.message : 'erro desconhecido';
  }

  private isTemporaryAiError(error: unknown): boolean {
    const message = this.errorMessage(error).toLowerCase();
    return (
      !this.isQuotaError(error) &&
      (message.includes('503') ||
      message.includes('high demand') ||
      message.includes('unavailable') ||
      message.includes('overloaded') ||
        message.includes('temporar'))
    );
  }

  private shouldFallbackToOpenRouter(
    error: unknown,
    input: string | Part[],
  ): boolean {
    return (
      !!this.openRouterApiKey &&
      !!this.promptText(input) &&
      (this.isTemporaryAiError(error) || this.isQuotaError(error))
    );
  }

  private isQuotaError(error: unknown): boolean {
    const message = this.errorMessage(error).toLowerCase();
    return (
      message.includes('429') ||
      message.includes('too many requests') ||
      message.includes('quota exceeded') ||
      message.includes('rate-limit') ||
      message.includes('rate limits')
    );
  }

  private sleep(ms: number): Promise<void> {
    return new Promise((resolve) => setTimeout(resolve, ms));
  }

  private promptText(input: string | Part[]): string | null {
    if (typeof input === 'string') return input;
    const text = input
      .map((part) => ('text' in part ? part.text : ''))
      .filter(Boolean)
      .join('\n')
      .trim();
    return text.length > 0 ? text : null;
  }

  private prettyAiError(error: unknown): string {
    if (this.isQuotaError(error)) {
      return 'limite temporario de uso atingido. Tente novamente em alguns minutos.';
    }

    if (this.isTemporaryAiError(error)) {
      return 'provedor temporariamente instavel. Tente novamente em alguns minutos.';
    }

    return this.errorMessage(error);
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
