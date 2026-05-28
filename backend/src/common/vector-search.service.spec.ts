import { ConfigService } from '@nestjs/config';

import { EmbeddingService } from './embedding.service';
import { VectorSearchService } from './vector-search.service';

describe('VectorSearchService', () => {
  it('busca exercicios por divisao usando embedding formatado para pgvector', async () => {
    const embeddingService = {
      formatVectorForPg: jest.fn().mockReturnValue('[0.1,0.2,0.3]'),
    } as unknown as EmbeddingService;

    const configService = {
      get: jest.fn((key: string) => {
        if (key === 'SUPABASE_URL') return 'https://example.supabase.co';
        if (key === 'SUPABASE_SERVICE_ROLE_KEY') return 'x'.repeat(40);
        return undefined;
      }),
    } as unknown as ConfigService;

    const service = new VectorSearchService(configService, embeddingService);
    const rpc = jest.fn().mockResolvedValue({
      data: [
        {
          id: '1',
          name: 'Agachamento Livre',
          description: 'Base para pernas',
          muscles: ['quadriceps', 'gluteos'],
          category: 'forca',
          difficulty: 'intermediario',
          similarity: 0.9,
        },
      ],
      error: null,
    });

    (service as unknown as { supabase: { rpc: jest.Mock } }).supabase = { rpc };

    const results = await service.searchExercisesByDivision(
      [0.1, 0.2, 0.3],
      'ABCDE-B',
      10,
    );

    expect(results).toHaveLength(1);
    expect(results[0].name).toBe('Agachamento Livre');
    expect(rpc).toHaveBeenCalledWith('search_exercises_by_division', {
      query_embedding: '[0.1,0.2,0.3]',
      filter_division: 'ABCDE-B',
      filter_body_type: null,
      match_count: 10,
    });
  });

  it('busca exercicios com metodologia e biotipo', async () => {
    const embeddingService = {
      formatVectorForPg: jest.fn().mockReturnValue('[0.1,0.2,0.3]'),
    } as unknown as EmbeddingService;

    const configService = {
      get: jest.fn((key: string) => {
        if (key === 'SUPABASE_URL') return 'https://example.supabase.co';
        if (key === 'SUPABASE_SERVICE_ROLE_KEY') return 'x'.repeat(40);
        return undefined;
      }),
    } as unknown as ConfigService;

    const service = new VectorSearchService(configService, embeddingService);
    const rpc = jest.fn().mockResolvedValue({ data: [], error: null });
    (service as unknown as { supabase: { rpc: jest.Mock } }).supabase = { rpc };

    await service.searchExercises(
      [0.1, 0.2, 0.3],
      { methodology: 'cariani', bodyType: 'ectomorfo' },
      10,
    );

    expect(rpc).toHaveBeenCalledWith('search_exercises', {
      query_embedding: '[0.1,0.2,0.3]',
      filter_division: null,
      filter_methodology: 'cariani',
      filter_body_type: 'ectomorfo',
      match_count: 10,
    });
  });
});
