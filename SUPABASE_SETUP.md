# FitAgent - Configuracao do Supabase e Backend

## Variaveis de ambiente necessarias

Crie um arquivo `.env` na raiz do projeto, no mesmo nivel de `backend/` e `lib/`:

```env
SUPABASE_URL=https://SEU_PROJETO.supabase.co
SUPABASE_ANON_KEY=sua_anon_key_aqui
SUPABASE_SERVICE_ROLE_KEY=sua_service_role_key_aqui
GEMINI_API_KEY=sua_chave_gemini_aqui
GEMINI_MODEL=gemini-2.5-flash
GEMINI_EMBEDDING_MODEL=gemini-embedding-001
PORT=3000
```

## Onde encontrar as chaves

1. `SUPABASE_URL` e `SUPABASE_ANON_KEY`: Supabase Dashboard > Project Settings > API.
2. `SUPABASE_SERVICE_ROLE_KEY`: Supabase Dashboard > Project Settings > API > `service_role`. Nunca exponha essa chave no Flutter.
3. `GEMINI_API_KEY`: Google AI Studio em `https://aistudio.google.com`.

## Setup inicial

### 1. Rodar migrations do banco

No Supabase Dashboard > SQL Editor, execute em ordem:

1. `supabase/migrations/0001_init.sql`
2. `supabase/migrations/0002_enable_pgvector.sql`
3. `supabase/migrations/0003_exercise_library.sql`
4. `supabase/migrations/0004_user_data_persistence.sql`
5. `supabase/migrations/0005_vector_search_function.sql`
6. `supabase/migrations/0006_idempotency_constraints.sql`

Se voce ja rodou as primeiras migrations antes desta atualizacao, execute apenas a `0006` no SQL Editor antes de rodar o seed novamente.

### 2. Popular catalogo de exercicios

```bash
cd backend
npm run seed:exercises
```

### 3. Configurar email de login por codigo

O app espera um codigo de 6 digitos. No Supabase, o conteudo do email e configurado no Dashboard:

1. Va em Authentication > Emails > Magic Link.
2. Troque o assunto para algo como `Seu codigo do FitAgent`.
3. Troque o corpo do email para mostrar o token, por exemplo:

```html
<h2>Seu codigo do FitAgent</h2>
<p>Use este codigo para entrar no app:</p>
<h1>{{ .Token }}</h1>
<p>Se voce nao pediu este acesso, ignore este email.</p>
```

4. Salve o template.

Depois disso, quando o app chamar o login por email, o Supabase vai enviar o codigo em vez de um email apenas com link. A sessao do Supabase fica salva no aparelho/navegador; entao, depois de entrar uma vez, o app abre logado nas proximas vezes ate o usuario tocar em sair.

### 4. Subir o backend

```bash
cd backend
npm run start:dev
```

### 5. Rodar o app Flutter

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://SEU_PROJETO.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=sua_anon_key_aqui
```

## Arquitetura

- Supabase Postgres: perfil, check-ins, treinos, dieta e chat.
- pgvector: catalogo de exercicios com embeddings semanticos.
- NestJS: validacao de sessao, busca vetorial RAG e chamada ao Gemini.
- Gemini: coach de IA com contexto relevante do catalogo.
