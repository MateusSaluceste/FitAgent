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
create table if not exists public.workout_plans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  week_start date not null,
  plan jsonb not null,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  unique(user_id, week_start)
);

alter table public.workout_plans enable row level security;

drop policy if exists "Usuário acessa só seus treinos"
  on public.workout_plans;

create policy "Usuário acessa só seus treinos"
  on public.workout_plans for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Tabela de planos de dieta semanais
create table if not exists public.diet_plans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  week_start date not null,
  plan jsonb not null,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  unique(user_id, week_start)
);

alter table public.diet_plans enable row level security;

drop policy if exists "Usuário acessa só sua dieta"
  on public.diet_plans;

create policy "Usuário acessa só sua dieta"
  on public.diet_plans for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Tabela de checkins diários (água, sono, peso)
create table if not exists public.daily_checkins (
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

drop policy if exists "Usuário acessa só seus checkins"
  on public.daily_checkins;

create policy "Usuário acessa só seus checkins"
  on public.daily_checkins for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Tabela de histórico de chat
create table if not exists public.chat_history (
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

drop trigger if exists on_workout_plans_updated on public.workout_plans;
create trigger on_workout_plans_updated
  before update on public.workout_plans
  for each row execute procedure public.handle_updated_at();

drop trigger if exists on_diet_plans_updated on public.diet_plans;
create trigger on_diet_plans_updated
  before update on public.diet_plans
  for each row execute procedure public.handle_updated_at();
