import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createClient, SupabaseClient } from '@supabase/supabase-js';

import { EmbeddingService } from './embedding.service';

export interface ExerciseResult {
  id: string;
  name: string;
  description: string;
  muscles?: string[];
  muscle_groups?: string[];
  category: string;
  difficulty: string;
  equipment?: string[];
  tags?: string[];
  sets_recommended?: string;
  reps_recommended?: string;
  rest_seconds?: number;
  division_day?: string;
  similarity: number;
}

export interface MealResult {
  id: string;
  name: string;
  description: string;
  meal_type: string;
  objective: string;
  macros_approx?: string;
  ingredients?: string[];
  tags?: string[];
  calories_approx?: number;
  similarity: number;
}

@Injectable()
export class VectorSearchService {
  private readonly logger = new Logger(VectorSearchService.name);
  private readonly supabase?: SupabaseClient;

  constructor(
    private readonly configService: ConfigService,
    private readonly embeddingService: EmbeddingService,
  ) {
    const supabaseUrl = this.configService.get<string>('SUPABASE_URL');
    const serviceRoleKey = this.configService.get<string>(
      'SUPABASE_SERVICE_ROLE_KEY',
    );

    if (
      !supabaseUrl ||
      !serviceRoleKey ||
      serviceRoleKey === 'sua_service_role_key_aqui' ||
      serviceRoleKey.startsWith('your_')
    ) {
      this.logger.warn(
        'SUPABASE_URL/SUPABASE_SERVICE_ROLE_KEY ausentes. Busca vetorial retornara vazio.',
      );
      this.supabase = undefined;
      return;
    }

    this.supabase = createClient(supabaseUrl, serviceRoleKey);
  }

  async searchExercises(
    embedding: number[],
    matchCount = 8,
  ): Promise<ExerciseResult[]> {
    if (!this.supabase) return [];

    try {
      const { data, error } = await this.supabase.rpc('search_exercises', {
        query_embedding: this.embeddingService.formatVectorForPg(embedding),
        match_count: matchCount,
      });

      if (error) throw new Error(error.message);
      return (data ?? []) as ExerciseResult[];
    } catch (error) {
      this.logger.error(`search_exercises: ${this.errorMessage(error)}`);
      return [];
    }
  }

  async searchExercisesByDivision(
    embedding: number[],
    division: string,
    matchCount = 8,
  ): Promise<ExerciseResult[]> {
    if (!this.supabase) return [];

    try {
      const { data, error } = await this.supabase.rpc(
        'search_exercises_by_division',
        {
          query_embedding: this.embeddingService.formatVectorForPg(embedding),
          filter_division: division,
          match_count: matchCount,
        },
      );

      if (error) throw new Error(error.message);
      return (data ?? []) as ExerciseResult[];
    } catch (error) {
      this.logger.error(
        `search_exercises_by_division: ${this.errorMessage(error)}`,
      );
      return [];
    }
  }

  async searchMeals(
    embedding: number[],
    mealType?: string,
    objective?: string,
    matchCount = 5,
  ): Promise<MealResult[]> {
    if (!this.supabase) return [];

    try {
      const { data, error } = await this.supabase.rpc('search_meals', {
        query_embedding: this.embeddingService.formatVectorForPg(embedding),
        filter_type: mealType ?? null,
        filter_objective: objective ?? null,
        match_count: matchCount,
      });

      if (error) throw new Error(error.message);
      return (data ?? []) as MealResult[];
    } catch (error) {
      this.logger.error(`search_meals: ${this.errorMessage(error)}`);
      return [];
    }
  }

  private errorMessage(error: unknown): string {
    return error instanceof Error ? error.message : 'erro desconhecido';
  }
}
