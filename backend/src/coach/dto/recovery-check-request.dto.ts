import { IsNumber, IsString } from 'class-validator';

export class RecoveryCheckRequestDto {
  @IsNumber()
  waterLiters!: number;

  @IsNumber()
  sleepHours!: number;

  @IsString()
  profileSummary!: string;
}
