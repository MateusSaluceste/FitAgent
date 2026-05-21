import { Body, Controller, Post, UseGuards } from '@nestjs/common';

import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { CurrentUser } from '../auth/current-user.decorator';
import { CalorieEstimateRequestDto } from './dto/calorie-estimate-request.dto';
import { ChatRequestDto } from './dto/chat-request.dto';
import { PlanRequestDto } from './dto/plan-request.dto';
import { RecoveryCheckRequestDto } from './dto/recovery-check-request.dto';
import { CoachService } from './coach.service';

@Controller('coach')
@UseGuards(SupabaseAuthGuard)
export class CoachController {
  constructor(private readonly coachService: CoachService) {}

  @Post('chat')
  async chat(
    @Body() body: ChatRequestDto,
    @CurrentUser() user: AuthenticatedUser,
  ) {
    const reply = await this.coachService.generateChatReply(body, user.id);
    return { reply };
  }

  @Post('diet')
  async diet(
    @Body() body: PlanRequestDto,
    @CurrentUser() user: AuthenticatedUser,
  ) {
    const plan = await this.coachService.generateDietPlan(
      body.preferences,
      user.id,
    );
    return { plan };
  }

  @Post('workout')
  async workout(
    @Body() body: PlanRequestDto,
    @CurrentUser() user: AuthenticatedUser,
  ) {
    const plan = await this.coachService.generateWorkoutPlan(
      body.preferences,
      user.id,
    );
    return { plan };
  }

  @Post('recovery-check')
  async recoveryCheck(
    @Body() body: RecoveryCheckRequestDto,
    @CurrentUser() user: AuthenticatedUser,
  ) {
    const analysis = await this.coachService.generateRecoveryCheck(
      body,
      user.id,
    );
    return { analysis };
  }

  @Post('calorie-estimate')
  async calorieEstimate(
    @Body() body: CalorieEstimateRequestDto,
    @CurrentUser() user: AuthenticatedUser,
  ) {
    const result = await this.coachService.estimateCalories(body, user.id);
    return { result };
  }
}
