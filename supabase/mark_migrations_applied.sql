insert into supabase_migrations.schema_migrations (version, name, statements) values
('0003', 'exercise_library', ARRAY[$SQL$
-- Catálogo de exercícios com embedding vetorial
create table public.exercise_library (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  description text not null,
  muscle_groups text[] not null,
  category text not null,
  difficulty text not null,
  equipment text[],
  duration_minutes int,
  calories_estimate int,
  tags text[],
  embedding extensions.vector(768),
  created_at timestamptz default now()
);

-- Index para busca vetorial eficiente (cosine similarity)
create index on public.exercise_library
using ivfflat (embedding extensions.vector_cosine_ops)
with (lists = 100);

-- RLS: leitura pública, escrita só para service_role
alter table public.exercise_library enable row level security;

create policy "Exercícios visíveis para todos os usuários autenticados"
  on public.exercise_library for select
  to authenticated
  using (true);
$SQL$]);

insert into supabase_migrations.schema_migrations (version, name, statements) values
('0004', 'user_data_persistence', ARRAY[$SQL$
-- Atualiza tabela profiles para incluir dados do onboarding
alter table public.profiles
  add column if not exists weight_kg numeric,
  add column if not exists height_cm numeric,
  add column if not exists goal text,
  add column if not exists dietary_restrictions text[],
  add column if not exists weekly_points int default 0,
  add column if not exists total_points int default 0,
  add column if not exists current_rank text default 'Bronze',
  add column if not exists current_streak int default 0;

-- Tabela de planos de treino semanais
create table public.workout_plans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  week_start date not null,
  plan jsonb not null,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  unique(user_id, week_start)
);

alter table public.workout_plans enable row level security;

create policy "Usuário acessa só seus treinos"
  on public.workout_plans for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Tabela de planos de dieta semanais
create table public.diet_plans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  week_start date not null,
  plan jsonb not null,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  unique(user_id, week_start)
);

alter table public.diet_plans enable row level security;

create policy "Usuário acessa só sua dieta"
  on public.diet_plans for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Tabela de checkins diários (água, sono, peso)
create table public.daily_checkins (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  date date not null,
  water_glasses int default 0,
  sleep_hours numeric default 0,
  weight_kg numeric,
  points_earned int default 0,
  created_at timestamptz default now(),
  unique(user_id, date)
);

alter table public.daily_checkins enable row level security;

create policy "Usuário acessa só seus checkins"
  on public.daily_checkins for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Tabela de histórico de chat
create table public.chat_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  role text not null check (role in ('user', 'assistant')),
  content text not null,
  created_at timestamptz default now()
);

alter table public.chat_history enable row level security;

create policy "Usuário acessa só seu histórico"
  on public.chat_history for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Função para atualizar updated_at automaticamente
create or replace function public.handle_updated_at()
returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

create trigger on_workout_plans_updated
  before update on public.workout_plans
  for each row execute procedure public.handle_updated_at();

create trigger on_diet_plans_updated
  before update on public.diet_plans
  for each row execute procedure public.handle_updated_at();
$SQL$]);

insert into supabase_migrations.schema_migrations (version, name, statements) values
('0005', 'vector_search_function', ARRAY[$SQL$
-- Função para busca vetorial de exercícios por similaridade coseno
create or replace function search_exercises(
  query_embedding extensions.vector(768),
  match_count int default 8,
  filter_category text default null,
  filter_difficulty text default null
)
returns table (
  id uuid,
  name text,
  description text,
  muscle_groups text[],
  category text,
  difficulty text,
  equipment text[],
  duration_minutes int,
  calories_estimate int,
  tags text[],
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
    e.muscle_groups,
    e.category,
    e.difficulty,
    e.equipment,
    e.duration_minutes,
    e.calories_estimate,
    e.tags,
    1 - (e.embedding <=> query_embedding) as similarity
  from public.exercise_library e
  where
    (filter_category is null or e.category = filter_category)
    and (filter_difficulty is null or e.difficulty = filter_difficulty)
  order by e.embedding <=> query_embedding
  limit match_count;
end;
$$;
$SQL$]);

insert into supabase_migrations.schema_migrations (version, name, statements) values
('0006', 'idempotency_constraints', ARRAY[$SQL$
-- Garante que seeds e upserts possam rodar mais de uma vez sem duplicar dados.

-- Remove duplicatas antigas do catalogo mantendo o registro mais recente por nome.
delete from public.exercise_library e
using (
  select id
  from (
    select
      id,
      row_number() over (
        partition by lower(trim(name))
        order by created_at desc, id desc
      ) as row_number
    from public.exercise_library
  ) ranked
  where ranked.row_number > 1
) duplicated
where e.id = duplicated.id;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'exercise_library_name_key'
      and conrelid = 'public.exercise_library'::regclass
  ) then
    alter table public.exercise_library
      add constraint exercise_library_name_key unique (name);
  end if;
end $$;

-- Necessario para upsert semanal de planos no Flutter.
delete from public.workout_plans p
using (
  select id
  from (
    select
      id,
      row_number() over (
        partition by user_id, week_start
        order by updated_at desc, created_at desc, id desc
      ) as row_number
    from public.workout_plans
  ) ranked
  where ranked.row_number > 1
) duplicated
where p.id = duplicated.id;

create unique index if not exists workout_plans_user_week_unique
  on public.workout_plans (user_id, week_start);

delete from public.diet_plans p
using (
  select id
  from (
    select
      id,
      row_number() over (
        partition by user_id, week_start
        order by updated_at desc, created_at desc, id desc
      ) as row_number
    from public.diet_plans
  ) ranked
  where ranked.row_number > 1
) duplicated
where p.id = duplicated.id;

create unique index if not exists diet_plans_user_week_unique
  on public.diet_plans (user_id, week_start);

notify pgrst, 'reload schema';
$SQL$]);

insert into supabase_migrations.schema_migrations (version, name, statements) values
('0007', 'meal_library', ARRAY[$SQL$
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
  embedding extensions.vector(768),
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
$SQL$]);
