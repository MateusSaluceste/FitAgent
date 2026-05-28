# Documentacao do Projeto - FitAgent

## Resumo

FitAgent e uma aplicacao fitness inteligente. O usuario registra perfil, objetivo, biotipo, metodologia de treino preferida, agua, sono, treino e dieta. A IA atua como coach, criando planos e respostas personalizadas com base em um banco vetorial.

## Problema

Aplicativos fitness comuns costumam oferecer planos genericos. O FitAgent busca resolver isso usando perfil individual, historico semanal e uma base de conhecimento vetorial para criar respostas mais contextualizadas.

## Solucao

A solucao combina:

- aplicativo Flutter;
- backend NestJS;
- Supabase para autenticacao e banco;
- pgvector para busca semantica;
- Gemini para geracao de resposta e embeddings;
- OpenRouter como fallback opcional.

## Arquitetura

```text
Flutter App
  |
  | HTTPS com token Supabase
  v
NestJS Backend
  |
  | valida token e perfil
  v
Supabase Postgres + pgvector
  |
  | contexto recuperado
  v
Gemini / OpenRouter
```

## Uso de Inteligencia Artificial

O FitAgent usa IA de duas formas:

1. **Embeddings**
   - Cada exercicio/refeicao do catalogo tem um vetor numerico.
   - A pergunta do usuario tambem vira vetor.
   - O banco retorna os itens semanticamente mais relevantes.

2. **Geracao**
   - A IA recebe o perfil do usuario e os itens recuperados pelo RAG.
   - A resposta e gerada em JSON para o app transformar em plano editavel.

## RAG

RAG significa Retrieval-Augmented Generation. No projeto:

- o usuario pede: "quero treino do Cariani para segunda";
- o backend detecta `cariani` e `CARIANI-SEG`;
- o Supabase busca exercicios filtrados por metodologia/divisao;
- a IA monta o treino usando esse contexto.

Isso evita que a IA invente qualquer exercicio fora do catalogo.

## Banco vetorial

O banco contem:

- exercicios por metodologia;
- exercicios por biotipo;
- refeicoes por objetivo e biotipo;
- embeddings de 768 dimensoes.

Campos importantes:

- `methodology`
- `body_type`
- `division_day`
- `sets_recommended`
- `reps_recommended`
- `rest_seconds`

## Seguranca

O projeto tem regra de seguranca medica:

- se o usuario mencionar dor, lesao, doenca, remedio, sintoma, diabetes, hipertensao, tontura etc., o backend bloqueia a geracao;
- o app recomenda procurar medico;
- para dieta, recomenda nutricionista;
- para treino, recomenda profissional de educacao fisica apos liberacao medica.

Essa regra fica no backend, antes da chamada para IA.

## Funcionalidades principais

- Login por magic link.
- Onboarding com perfil fitness.
- Dashboard semanal.
- Ranking por pontos.
- Controle de agua e sono.
- Cooldown de 12 horas para evitar marcar/desmarcar metas repetidamente.
- Geracao de treino.
- Geracao de dieta.
- Chat com IA.
- Estimativa de calorias.
- Persistencia no Supabase.

## Testes executados

- Testes unitarios do backend.
- Testes de parsing de plano de treino e dieta.
- Testes de bloqueio medico.
- Teste de fallback OpenRouter.
- Testes de cooldown antes/depois de 12h.
- Testes de agua e sono por dia.
- Teste de ranking maximo.
- Teste de auth/RLS com usuario temporario.
- Build web de producao.

## Como apresentar

1. Mostrar login/onboarding.
2. Mostrar perfil com biotipo/metodologia.
3. Gerar treino: exemplo "treino do Cariani para segunda".
4. Gerar dieta: exemplo "sou ectomorfo e quero ganhar massa".
5. Mostrar bloqueio medico: exemplo "estou com dor no peito, posso treinar?"
6. Mostrar dashboard com ranking, agua e sono.
7. Explicar que a IA usa RAG, e nao apenas prompt solto.

## Perguntas provaveis

**Por que usar backend?**  
Para proteger chaves sensiveis, validar autenticacao, acessar Supabase com service role e controlar as regras de seguranca.

**Por que usar RAG?**  
Para reduzir respostas inventadas e usar dados estruturados do proprio projeto.

**Como voces evitam respostas medicas perigosas?**  
O backend detecta termos de risco e bloqueia antes de chamar a IA.

**O que acontece se a IA principal falhar?**  
O backend tenta novamente e pode usar OpenRouter como fallback.

**Como os dados ficam salvos?**  
No Supabase, com RLS para que cada usuario acesse apenas seus proprios dados.
