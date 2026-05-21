import { IsOptional, IsString, MaxLength } from 'class-validator';

export class PlanRequestDto {
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  preferences?: string;
}
