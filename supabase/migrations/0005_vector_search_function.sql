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
