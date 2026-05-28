# FitAgent

FitAgent e um aplicativo fitness com Flutter, Supabase, NestJS e IA generativa. O app permite que o usuario acompanhe treino, dieta, agua, sono, ranking e converse com um coach de IA. A IA usa RAG com banco vetorial para montar respostas com base em exercicios e refeicoes cadastrados, incluindo metodologias de treino e biotipos.

## Funcionalidades

- Login por link magico com Supabase Auth.
- Onboarding com objetivo, biotipo, restricoes, divisao de treino e metodologia preferida.
- Dashboard semanal com pontos, ranking, streak, treino, dieta, agua e sono.
- Geracao de treino com IA e banco vetorial.
- Geracao de dieta com IA e banco vetorial.
- Chat com coach de IA.
- Estimativa de calorias por texto/imagem.
- Persistencia de perfil, planos, check-ins e historico de chat no Supabase.
- Bloqueio de respostas medicas: dor, lesao, doenca, sintomas, remedios e casos similares direcionam o usuario a procurar medico.

## Tecnologias

- Flutter / Dart para frontend mobile/web.
- NestJS / TypeScript para backend.
- Supabase Auth e Postgres.
- pgvector para busca semantica.
- Google Gemini para geracao de texto e embeddings.
- OpenRouter como fallback opcional quando Gemini atinge cota ou fica instavel.

## Estrutura

```text
FitAgent/
  lib/                         App Flutter
  backend/                     API NestJS
  supabase/migrations/         Estrutura do banco e RPCs vetoriais
  test/                        Testes Flutter
```

## Como a IA funciona

1. O usuario pede um treino, dieta ou conselho no chat.
2. O backend identifica objetivo, biotipo, metodologia e divisao de treino.
3. O texto do usuario e transformado em embedding.
4. O Supabase/pgvector busca exercicios ou refeicoes semanticamente proximos.
5. O Gemini recebe o contexto recuperado e gera a resposta.
6. Se o Gemini falhar por cota/instabilidade, o backend tenta OpenRouter, se configurado.

As buscas usam dados seedados em `exercise_library` e `meal_library`, com campos como:

- `methodology`: `cariani`, `muzy`, `ramon_dino`, `balestrin`, `geral`.
- `body_type`: `ectomorfo`, `mesomorfo`, `endomorfo`.
- `division_day`: exemplo `CARIANI-SEG`, `MUZY-PEITO-TRI`, `BALESTRIN-A`.

## Seguranca medica

O FitAgent nao deve diagnosticar nem prescrever condutas medicas. O backend bloqueia antes de chamar a IA quando detecta:

- dor, lesao, doenca, sintomas, tontura, febre;
- remedios/medicamentos;
- diabetes, hipertensao, problemas cardiacos;
- cirurgia, fratura, gravidez/gestante;
- pedidos para saber se algo e "seguro" em contexto medico.

Nesses casos, o app orienta procurar medico. Em dieta, tambem recomenda nutricionista habilitado. Em treino, recomenda profissional de educacao fisica apos liberacao medica.

## Requisitos

- Flutter SDK instalado.
- Node.js instalado.
- Conta Supabase.
- Chave Gemini API.
- Opcional: chave OpenRouter.

## Variaveis de ambiente

Crie um arquivo `.env` na raiz do projeto:

```env
GEMINI_API_KEY=sua_chave_gemini
GEMINI_MODEL=gemini-2.5-flash
GEMINI_EMBEDDING_MODEL=gemini-embedding-001
PORT=3000

OPENROUTER_API_KEY=
OPENROUTER_MODEL=openai/gpt-4o-mini

SUPABASE_URL=https://seu-projeto.supabase.co
SUPABASE_ANON_KEY=sua_anon_key
SUPABASE_SERVICE_ROLE_KEY=sua_service_role_key
```

Nunca exponha `SUPABASE_SERVICE_ROLE_KEY` no frontend.

## Banco de dados

Use as migrations em `supabase/migrations/`.

Com Supabase CLI:

```bash
npx supabase db push
```

Ou execute os arquivos SQL no painel do Supabase, em ordem.

Depois rode o seed vetorial:

```bash
cd backend
npm install
npm run seed:exercises
```

O seed popula exercicios e refeicoes com embeddings de 768 dimensoes.

## Executar localmente

### Backend

```bash
cd backend
npm install
npm run start:dev
```

API local:

```text
http://localhost:3000/api
```

### Flutter Web

```bash
flutter pub get
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080 \
  --dart-define=SUPABASE_URL=https://seu-projeto.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=sua_anon_key \
  --dart-define=API_BASE_URL=http://localhost:3000/api
```

App local:

```text
http://localhost:8080
```

## Build para producao

Backend:

```bash
cd backend
npm run build
npm run start:prod
```

Flutter Web:

```bash
flutter build web \
  --dart-define=SUPABASE_URL=https://seu-projeto.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=sua_anon_key \
  --dart-define=API_BASE_URL=https://url-do-backend/api
```

Importante: em producao, `API_BASE_URL` nao pode ser `localhost`.

## Testes

Backend:

```bash
cd backend
npm test -- --runInBand
npm run build
```

Flutter:

```bash
flutter test
flutter analyze
flutter build web --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=... --dart-define=API_BASE_URL=...
```

Ultima QA executada:

- Backend tests: 9/9.
- Flutter tests: 13/13.
- Flutter analyze: sem erros.
- Backend build: ok.
- Flutter build web: ok.
- Auth/RLS testado com usuario temporario.
- Bloqueio medico testado por endpoint real.
- Cooldown de conclusao testado antes e depois de 12h.

## Checklist de entrega

- Entregar codigo-fonte por repositorio ou ZIP.
- Incluir este README.
- Incluir `SUPABASE_SETUP.md`.
- Nao enviar `.env` com chaves reais se o repositorio for publico.
- Informar as variaveis necessarias para execucao.
- Rodar `flutter test`, `flutter analyze`, `npm test` e `npm run build` antes de enviar.

## Observacoes para avaliacao

O diferencial tecnico do projeto e a combinacao de IA generativa com RAG vetorial, perfil do usuario e regras de seguranca. A IA nao responde apenas de forma generica: ela consulta exercicios e refeicoes reais cadastrados no banco, filtrando por metodologia e biotipo antes de gerar o resultado.
