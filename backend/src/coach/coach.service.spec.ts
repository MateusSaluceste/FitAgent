import { ConfigService } from '@nestjs/config';

import { EmbeddingService } from '../common/embedding.service';
import { VectorSearchService } from '../common/vector-search.service';
import { CoachService } from './coach.service';

describe('CoachService', () => {
  it('usa exercicios recuperados por RAG ao gerar treino', async () => {
    const configService = {
      get: jest.fn((key: string) => {
        if (key === 'GEMINI_API_KEY') return 'g'.repeat(40);
        if (key === 'GEMINI_MODEL') return 'gemini-test';
        return undefined;
      }),
    } as unknown as ConfigService;

    const vectorSearchService = {
      searchExercises: jest.fn().mockResolvedValue([
        {
          id: '2',
          name: 'Supino Reto com Barra',
          description: 'Treino de peito com barra',
          muscles: ['peitoral', 'triceps', 'deltoide anterior'],
          category: 'forca',
          difficulty: 'iniciante',
          equipment: ['barra', 'banco'],
          sets_recommended: '4',
          reps_recommended: '6-8',
          rest_seconds: 120,
          tags: ['peito'],
          similarity: 0.8,
        },
      ]),
    } as unknown as VectorSearchService;

    const embeddingService = {
      generateEmbedding: jest.fn().mockResolvedValue([0.1, 0.2, 0.3]),
    } as unknown as EmbeddingService;

    const service = new CoachService(
      configService,
      vectorSearchService,
      embeddingService,
    );
    const generateContent = jest.fn().mockResolvedValue({
      response: { text: () => '{"segunda":[]}' },
    });
    (service as unknown as { model: { generateContent: jest.Mock } }).model = {
      generateContent,
    };

    const plan = await service.generateWorkoutPlan(
      'treino de peito iniciante sem equipamento',
      'user-1',
    );

    expect(plan).toBe('{"segunda":[]}');
    expect(embeddingService.generateEmbedding).toHaveBeenCalledWith(
      expect.stringContaining('treino de peito iniciante sem equipamento'),
    );
    expect(vectorSearchService.searchExercises).toHaveBeenCalledWith(
      [0.1, 0.2, 0.3],
      {
        division: 'ABCDE-E',
        methodology: null,
        bodyType: null,
      },
      10,
    );
    expect(generateContent).toHaveBeenCalledWith(
      expect.stringContaining('Supino Reto com Barra'),
    );
  });

  it('bloqueia treino quando usuario menciona dor ou lesao', async () => {
    const service = new CoachService(
      { get: jest.fn(() => undefined) } as unknown as ConfigService,
      { searchExercises: jest.fn() } as unknown as VectorSearchService,
      { generateEmbedding: jest.fn() } as unknown as EmbeddingService,
    );

    const raw = await service.generateWorkout(
      { goal: 'hipertrofia' },
      'tenho dor no joelho, monta treino pesado de perna',
    );
    const parsed = JSON.parse(raw) as {
      days: Array<{ exercises: Array<{ name: string }> }>;
      tips: string[];
    };

    expect(parsed.days[0].exercises[0].name).toContain('Sem treino');
    expect(parsed.tips.join(' ')).toContain('medico');
  });

  it('bloqueia chat medico sem chamar modelo generativo', async () => {
    const service = new CoachService(
      { get: jest.fn(() => undefined) } as unknown as ConfigService,
      {} as unknown as VectorSearchService,
      {} as unknown as EmbeddingService,
    );

    const reply = await service.generateChatReply({
      message: 'sou diabético e senti tontura no treino, posso continuar?',
      history: [],
    });

    expect(reply).toContain('Procure um medico');
    expect(reply).toContain('nao pode diagnosticar');
  });

  it('bloqueia estimativa alimentar quando descricao menciona condicao medica', async () => {
    const service = new CoachService(
      { get: jest.fn(() => undefined) } as unknown as ConfigService,
      {} as unknown as VectorSearchService,
      {} as unknown as EmbeddingService,
    );

    const raw = await service.estimateCalories({
      description: 'sou hipertenso, esse prato e seguro?',
    });
    const parsed = JSON.parse(raw) as { tip: string };

    expect(parsed.tip).toContain('Procure um medico');
    expect(parsed.tip).toContain('nutricionista');
  });

  it('bloqueia dieta quando usuario menciona doenca', async () => {
    const service = new CoachService(
      { get: jest.fn(() => undefined) } as unknown as ConfigService,
      { searchMeals: jest.fn() } as unknown as VectorSearchService,
      { generateEmbedding: jest.fn() } as unknown as EmbeddingService,
    );

    const raw = await service.generateDiet(
      { goal: 'emagrecimento' },
      'tenho diabetes e quero dieta low carb agressiva',
    );
    const parsed = JSON.parse(raw) as {
      days: Array<{ meals: Array<{ name: string }> }>;
      tips: string[];
    };

    expect(parsed.days[0].meals[0].name).toContain('Avaliacao');
    expect(parsed.tips.join(' ')).toContain('medico');
    expect(parsed.tips.join(' ')).toContain('nutricionista');
  });

  it('usa OpenRouter como fallback quando Gemini bate cota', async () => {
    const configService = {
      get: jest.fn((key: string) => {
        if (key === 'GEMINI_API_KEY') return 'g'.repeat(40);
        if (key === 'GEMINI_MODEL') return 'gemini-test';
        if (key === 'OPENROUTER_API_KEY') return 'sk-or-' + 'x'.repeat(40);
        if (key === 'OPENROUTER_MODEL') return 'openai/gpt-4o-mini';
        return undefined;
      }),
    } as unknown as ConfigService;

    const service = new CoachService(
      configService,
      {} as unknown as VectorSearchService,
      {} as unknown as EmbeddingService,
    );
    const generateContent = jest
      .fn()
      .mockRejectedValue(new Error('429 Too Many Requests quota exceeded'));
    (service as unknown as { model: { generateContent: jest.Mock } }).model = {
      generateContent,
    };

    const originalFetch = global.fetch;
    global.fetch = jest.fn().mockResolvedValue({
      ok: true,
      json: async () => ({
        choices: [{ message: { content: 'Resposta pelo fallback OpenRouter' } }],
      }),
    } as Response);

    try {
      const result = await (
        service as unknown as {
          generate(input: string): Promise<string>;
        }
      ).generate('Dica curta de treino');

      expect(result).toBe('Resposta pelo fallback OpenRouter');
      expect(global.fetch).toHaveBeenCalledWith(
        'https://openrouter.ai/api/v1/chat/completions',
        expect.objectContaining({
          method: 'POST',
        }),
      );
    } finally {
      global.fetch = originalFetch;
    }
  });
});
