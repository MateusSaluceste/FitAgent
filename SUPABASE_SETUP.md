# Supabase Setup - FitAgent

Este guia descreve como configurar o Supabase usado pelo FitAgent.

## 1. Criar projeto

Crie um projeto no Supabase e copie:

- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `SUPABASE_SERVICE_ROLE_KEY`

Coloque essas variaveis no `.env` da raiz do projeto. A chave `service_role` deve ficar somente no backend.

## 2. Aplicar migrations

Preferencialmente use Supabase CLI:

```bash
npx supabase db push
```

Se for aplicar manualmente pelo SQL Editor, execute os arquivos em `supabase/migrations/` em ordem:

```text
0001_init.sql
0002_enable_pgvector.sql
0003_exercise_library.sql
0004_user_data_persistence.sql
0005_vector_search_function.sql
0006_idempotency_constraints.sql
0007_meal_library.sql
0008_real_methodologies_vector_filters.sql
0009_align_vector_dimensions_768.sql
0010_prioritize_exact_vector_filters.sql
```

## 3. Tabelas principais

- `profiles`: perfil, onboarding, pontos e preferencias.
- `daily_checkins`: agua, sono e peso por dia.
- `workout_plans`: plano semanal de treino.
- `diet_plans`: plano semanal de dieta.
- `chat_history`: historico do chat.
- `exercise_library`: catalogo vetorial de exercicios.
- `meal_library`: catalogo vetorial de refeicoes.

## 4. pgvector

O projeto usa a extensao `vector` e embeddings de 768 dimensoes.

As principais RPCs sao:

- `search_exercises`
- `search_exercises_by_division`
- `search_meals`

Essas funcoes filtram por divisao, metodologia, objetivo e biotipo.

## 5. Seed vetorial

Depois das migrations:

```bash
cd backend
npm install
npm run seed:exercises
```

O seed usa `GEMINI_API_KEY` para gerar embeddings e popula:

- exercicios com metodologias Cariani, Muzy, Ramon Dino, Balestrin e geral;
- exercicios especificos por biotipo;
- refeicoes por objetivo e biotipo.

## 6. Auth

O app usa login por magic link:

1. Va em Supabase Dashboard > Authentication > Email Templates.
2. Configure o template de Magic Link.
3. Em producao, configure as URLs permitidas/redirects do dominio onde o Flutter Web sera hospedado.

Para testar localmente, o frontend roda em:

```text
http://localhost:8080
```

O backend roda em:

```text
http://localhost:3000/api
```

## 7. Variaveis de ambiente esperadas

```env
SUPABASE_URL=
SUPABASE_ANON_KEY=
SUPABASE_SERVICE_ROLE_KEY=
GEMINI_API_KEY=
GEMINI_MODEL=gemini-2.5-flash
GEMINI_EMBEDDING_MODEL=gemini-embedding-001
OPENROUTER_API_KEY=
OPENROUTER_MODEL=openai/gpt-4o-mini
PORT=3000
```

`OPENROUTER_API_KEY` e opcional, mas recomendado para fallback quando o Gemini atingir cota.
