import {
  Injectable,
  InternalServerErrorException,
  Logger,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { GoogleGenerativeAI } from '@google/generative-ai';

@Injectable()
export class EmbeddingService {
  private readonly logger = new Logger(EmbeddingService.name);
  private readonly genAI: GoogleGenerativeAI;
  private readonly embeddingModel: string;

  constructor(private readonly configService: ConfigService) {
    const apiKey = this.configService.get<string>('GEMINI_API_KEY');
    if (!apiKey || apiKey.startsWith('your_') || apiKey === 'sua_chave_aqui') {
      throw new InternalServerErrorException(
        'GEMINI_API_KEY nao configurada no backend.',
      );
    }

    this.genAI = new GoogleGenerativeAI(apiKey);
    this.embeddingModel = this.configService.get<string>(
      'GEMINI_EMBEDDING_MODEL',
      'gemini-embedding-001',
    );
  }

  /**
   * Gera embedding vetorial de 768 dimensoes para o pgvector do projeto.
   * Usado tanto para indexar exercicios quanto para buscar por query do usuario.
   */
  async generateEmbedding(text: string): Promise<number[]> {
    try {
      const model = this.genAI.getGenerativeModel({
        model: this.embeddingModel,
      });

      const result = await model.embedContent({
        content: { role: 'user', parts: [{ text }] },
        outputDimensionality: 768,
      } as Parameters<typeof model.embedContent>[0]);
      return result.embedding.values;
    } catch (error) {
      const reason =
        error instanceof Error ? error.message : 'erro desconhecido';
      this.logger.error(`Erro ao gerar embedding: ${reason}`);
      throw error;
    }
  }

  /**
   * Converte array de números para formato de vetor do pgvector: '[0.1,0.2,...]'.
   */
  formatVectorForPg(embedding: number[]): string {
    return `[${embedding.join(',')}]`;
  }
}
