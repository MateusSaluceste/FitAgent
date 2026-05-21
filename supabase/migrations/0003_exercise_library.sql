-- Catálogo de exercícios com embedding vetorial
create table if not exists public.exercise_library (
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
  embedding extensions.vector(3072),
  created_at timestamptz default now()
);

-- Index para busca vetorial eficiente (cosine similarity)
create index if not exists exercise_library_embedding_idx
  on public.exercise_library
  using ivfflat (embedding extensions.vector_cosine_ops)
  with (lists = 100);

-- RLS: leitura pública, escrita só para service_role
alter table public.exercise_library enable row level security;

drop policy if exists "Exercícios visíveis para todos os usuários autenticados"
  on public.exercise_library;

create policy "Exercícios visíveis para todos os usuários autenticados"
  on public.exercise_library for select
  to authenticated
  using (true);
