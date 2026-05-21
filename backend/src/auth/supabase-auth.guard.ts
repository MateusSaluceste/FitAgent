import {
  CanActivate,
  ExecutionContext,
  Injectable,
  Logger,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { Request } from 'express';

export interface AuthenticatedUser {
  id: string;
  email?: string;
  role?: string;
}

export interface AuthenticatedRequest extends Request {
  user?: AuthenticatedUser;
}

interface CachedUser {
  user: AuthenticatedUser;
  expiresAt: number;
}

@Injectable()
export class SupabaseAuthGuard implements CanActivate {
  private readonly logger = new Logger(SupabaseAuthGuard.name);
  private readonly supabaseUrl?: string;
  private readonly anonKey?: string;
  private readonly cache = new Map<string, CachedUser>();
  private readonly cacheTtlMs = 60_000;

  constructor(private readonly configService: ConfigService) {
    this.supabaseUrl = this.configService.get<string>('SUPABASE_URL');
    this.anonKey = this.configService.get<string>('SUPABASE_ANON_KEY');
    if (!this.supabaseUrl || !this.anonKey) {
      this.logger.warn(
        'SUPABASE_URL ou SUPABASE_ANON_KEY ausentes. Rotas protegidas vao recusar todo request.',
      );
    }
  }

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();

    if (!this.supabaseUrl || !this.anonKey) {
      throw new UnauthorizedException(
        'Backend sem SUPABASE_URL/SUPABASE_ANON_KEY. Configure o .env e reinicie.',
      );
    }

    const authHeader = request.headers['authorization'];
    if (!authHeader || typeof authHeader !== 'string') {
      throw new UnauthorizedException('Header Authorization ausente.');
    }

    const [scheme, token] = authHeader.split(' ');
    if (scheme?.toLowerCase() !== 'bearer' || !token) {
      throw new UnauthorizedException('Authorization deve ser Bearer <token>.');
    }

    const cached = this.cache.get(token);
    if (cached && cached.expiresAt > Date.now()) {
      request.user = cached.user;
      return true;
    }

    let response: Response;
    try {
      response = await fetch(`${this.supabaseUrl}/auth/v1/user`, {
        method: 'GET',
        headers: {
          apikey: this.anonKey,
          Authorization: `Bearer ${token}`,
        },
      });
    } catch (error) {
      const reason = error instanceof Error ? error.message : 'erro de rede';
      this.logger.error(`Falha ao contatar Supabase: ${reason}`);
      throw new UnauthorizedException(
        `Nao consegui validar a sessao: ${reason}`,
      );
    }

    if (response.status === 401 || response.status === 403) {
      throw new UnauthorizedException('Sessao invalida ou expirada.');
    }

    if (!response.ok) {
      this.logger.warn(`Supabase verify retornou ${response.status}`);
      throw new UnauthorizedException(
        `Supabase respondeu ${response.status} ao validar sessao.`,
      );
    }

    let payload: unknown;
    try {
      payload = await response.json();
    } catch {
      throw new UnauthorizedException('Resposta invalida do Supabase verify.');
    }

    const user = this.parseUser(payload);
    if (!user) {
      throw new UnauthorizedException('Resposta do Supabase sem user id.');
    }

    this.cache.set(token, { user, expiresAt: Date.now() + this.cacheTtlMs });
    if (this.cache.size > 1000) this.pruneCache();

    request.user = user;
    return true;
  }

  private parseUser(payload: unknown): AuthenticatedUser | null {
    if (!payload || typeof payload !== 'object') return null;
    const p = payload as Record<string, unknown>;
    const id = p.id;
    if (typeof id !== 'string' || id.length === 0) return null;
    return {
      id,
      email: typeof p.email === 'string' ? p.email : undefined,
      role: typeof p.role === 'string' ? p.role : undefined,
    };
  }

  private pruneCache(): void {
    const now = Date.now();
    for (const [token, entry] of this.cache.entries()) {
      if (entry.expiresAt <= now) this.cache.delete(token);
    }
  }
}
