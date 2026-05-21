-- FitAgent: catalogo profissional para RAG de treino e dieta.

create extension if not exists vector with schema extensions;

alter table public.exercise_library
  add column if not exists muscles text[] default '{}',
  add column if not exists division_day text,
  add column if not exists sets_recommended text,
  add column if not exists reps_recommended text,
  add column if not exists rest_seconds integer default 60;

update public.exercise_library
set muscles = muscle_groups
where (muscles is null or cardinality(muscles) = 0)
  and muscle_groups is not null;

alter table public.profiles
  add column if not exists preferred_division text;

create table if not exists public.meal_library (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  description text not null,
  meal_type text not null,
  objective text not null,
  macros_approx text,
  ingredients text[] default '{}',
  tags text[] default '{}',
  calories_approx integer,
  embedding extensions.vector(3072),
  created_at timestamptz default now()
);

alter table public.meal_library enable row level security;

drop policy if exists "Refeicoes visiveis para usuarios autenticados"
  on public.meal_library;

create policy "Refeicoes visiveis para usuarios autenticados"
  on public.meal_library for select
  to authenticated
  using (true);

create index if not exists meal_library_embedding_idx
  on public.meal_library using hnsw (embedding extensions.vector_cosine_ops);
create index if not exists meal_library_objective_idx
  on public.meal_library (objective);
create index if not exists meal_library_type_idx
  on public.meal_library (meal_type);
create index if not exists exercise_library_division_day_idx
  on public.exercise_library (division_day);

create or replace function public.search_meals(
  query_embedding extensions.vector(768),
  filter_type text default null,
  filter_objective text default null,
  match_count int default 5
)
returns table (
  id uuid,
  name text,
  description text,
  meal_type text,
  objective text,
  macros_approx text,
  ingredients text[],
  tags text[],
  calories_approx integer,
  similarity float
)
language plpgsql
as $$
begin
  return query
  select
    m.id,
    m.name,
    m.description,
    m.meal_type,
    m.objective,
    m.macros_approx,
    m.ingredients,
    m.tags,
    m.calories_approx,
    1 - (m.embedding <=> query_embedding) as similarity
  from public.meal_library m
  where
    (filter_type is null or m.meal_type = filter_type)
    and (filter_objective is null or m.objective = filter_objective)
    and m.embedding is not null
  order by m.embedding <=> query_embedding
  limit match_count;
end;
$$;

create or replace function public.search_exercises_by_division(
  query_embedding extensions.vector(768),
  filter_division text default null,
  match_count int default 8
)
returns table (
  id uuid,
  name text,
  description text,
  muscles text[],
  muscle_groups text[],
  category text,
  difficulty text,
  equipment text[],
  tags text[],
  sets_recommended text,
  reps_recommended text,
  rest_seconds integer,
  division_day text,
  similarity float
)
language plpgsql
as $$
begin
  return query
  select
    e.id,
    e.name,
    e.description,
    coalesce(e.muscles, e.muscle_groups),
    e.muscle_groups,
    e.category,
    e.difficulty,
    e.equipment,
    e.tags,
    e.sets_recommended,
    e.reps_recommended,
    e.rest_seconds,
    e.division_day,
    1 - (e.embedding <=> query_embedding) as similarity
  from public.exercise_library e
  where
    (filter_division is null or e.division_day = filter_division)
    and e.embedding is not null
  order by e.embedding <=> query_embedding
  limit match_count;
end;
$$;

create or replace function public.search_exercises(
  query_embedding extensions.vector(768),
  match_count int default 8
)
returns table (
  id uuid,
  name text,
  description text,
  muscles text[],
  muscle_groups text[],
  category text,
  difficulty text,
  equipment text[],
  tags text[],
  sets_recommended text,
  reps_recommended text,
  rest_seconds integer,
  division_day text,
  similarity float
)
language plpgsql
as $$
begin
  return query
  select
    e.id,
    e.name,
    e.description,
    coalesce(e.muscles, e.muscle_groups),
    e.muscle_groups,
    e.category,
    e.difficulty,
    e.equipment,
    e.tags,
    e.sets_recommended,
    e.reps_recommended,
    e.rest_seconds,
    e.division_day,
    1 - (e.embedding <=> query_embedding) as similarity
  from public.exercise_library e
  where e.embedding is not null
  order by e.embedding <=> query_embedding
  limit match_count;
end;
$$;
