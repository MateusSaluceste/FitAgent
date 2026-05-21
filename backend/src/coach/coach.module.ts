import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';

import { AuthModule } from '../auth/auth.module';
import { EmbeddingService } from '../common/embedding.service';
import { VectorSearchService } from '../common/vector-search.service';
import { CoachController } from './coach.controller';
import { CoachService } from './coach.service';

@Module({
  imports: [ConfigModule, AuthModule],
  controllers: [CoachController],
  providers: [CoachService, EmbeddingService, VectorSearchService],
})
export class CoachModule {}
