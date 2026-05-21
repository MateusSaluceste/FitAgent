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
      searchExercisesByDivision: jest.fn().mockResolvedValue([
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
    expect(vectorSearchService.searchExercisesByDivision).toHaveBeenCalledWith(
      [0.1, 0.2, 0.3],
      'ABCDE-E',
      10,
    );
    expect(generateContent).toHaveBeenCalledWith(
      expect.stringContaining('Supino Reto com Barra'),
    );
  });
});
