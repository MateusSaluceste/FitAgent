-- ============================================================
-- supabase/migrations/0001_init.sql
-- ============================================================
-- FitAgent â€” schema inicial
-- Roda este SQL no Supabase Dashboard > SQL Editor > New query > Run.

-- Tabela de perfil do usuario, 1:1 com auth.users
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  name text,
  weight_kg numeric,
  height_cm numeric,
  biotype text,
  goal text,
  medical_restrictions text,
  onboarding_complete boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Mantem updated_at atualizado
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- Cria automaticamente um profile quando um user faz signup
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, email)
  values (new.id, new.email)
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Row Level Security: cada user so ve e edita o proprio profile
alter table public.profiles enable row level security;

drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own"
  on public.profiles for select
  using (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles for update
  using (auth.uid() = id)
  with check (auth.uid() = id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
  on public.profiles for insert
  with check (auth.uid() = id);


-- ============================================================
-- supabase/migrations/0002_enable_pgvector.sql
-- ============================================================
-- Habilita a extensÃ£o pgvector no Supabase
create extension if not exists vector with schema extensions;


-- ============================================================
-- supabase/migrations/0003_exercise_library.sql
-- ============================================================
-- CatÃ¡logo de exercÃ­cios com embedding vetorial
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

-- RLS: leitura pÃºblica, escrita sÃ³ para service_role
alter table public.exercise_library enable row level security;

create policy "ExercÃ­cios visÃ­veis para todos os usuÃ¡rios autenticados"
  on public.exercise_library for select
  to authenticated
  using (true);


-- ============================================================
-- supabase/migrations/0004_user_data_persistence.sql
-- ============================================================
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

create policy "UsuÃ¡rio acessa sÃ³ seus treinos"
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

create policy "UsuÃ¡rio acessa sÃ³ sua dieta"
  on public.diet_plans for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Tabela de checkins diÃ¡rios (Ã¡gua, sono, peso)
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

create policy "UsuÃ¡rio acessa sÃ³ seus checkins"
  on public.daily_checkins for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Tabela de histÃ³rico de chat
create table public.chat_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  role text not null check (role in ('user', 'assistant')),
  content text not null,
  created_at timestamptz default now()
);

alter table public.chat_history enable row level security;

create policy "UsuÃ¡rio acessa sÃ³ seu histÃ³rico"
  on public.chat_history for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- FunÃ§Ã£o para atualizar updated_at automaticamente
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


-- ============================================================
-- supabase/migrations/0005_vector_search_function.sql
-- ============================================================
-- FunÃ§Ã£o para busca vetorial de exercÃ­cios por similaridade coseno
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


notify pgrst, 'reload schema';


-- ============================================================
-- supabase/migrations/0006_idempotency_constraints.sql
-- ============================================================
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
