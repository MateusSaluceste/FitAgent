import { IsOptional, IsString, MaxLength } from 'class-validator';

export class CalorieEstimateRequestDto {
  @IsOptional()
  @IsString()
  @MaxLength(4000)
  description?: string;

  @IsOptional()
  @IsString()
  @MaxLength(8_000_000)
  imageBase64?: string;

  @IsOptional()
  @IsString()
  mimeType?: string;
}
