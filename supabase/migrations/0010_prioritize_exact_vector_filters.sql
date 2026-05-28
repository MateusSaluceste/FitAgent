-- Prioriza matches exatos de metodologia e biotipo antes de itens gerais.

create or replace function public.search_meals(
  query_embedding extensions.vector(768),
  filter_type text default null,
  filter_objective text default null,
  filter_body_type text default null,
  match_count int default 5
)
returns table (
  id uuid,
  name text,
  description text,
  meal_type text,
  objective text,
  body_type text,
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
    m.body_type,
    m.macros_approx,
    m.ingredients,
    m.tags,
    m.calories_approx,
    1 - (m.embedding <=> query_embedding) as similarity
  from public.meal_library m
  where
    (filter_type is null or m.meal_type = filter_type)
    and (filter_objective is null or m.objective = filter_objective)
    and (filter_body_type is null or m.body_type = filter_body_type or m.body_type is null)
    and m.embedding is not null
  order by
    case
      when filter_body_type is null then 0
      when m.body_type = filter_body_type then 0
      else 1
    end,
    m.embedding <=> query_embedding
  limit match_count;
end;
$$;

create or replace function public.search_exercises(
  query_embedding extensions.vector(768),
  filter_division text default null,
  filter_methodology text default null,
  filter_body_type text default null,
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
  methodology text,
  body_type text,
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
    e.methodology,
    e.body_type,
    1 - (e.embedding <=> query_embedding) as similarity
  from public.exercise_library e
  where
    (filter_division is null or e.division_day = filter_division)
    and (filter_methodology is null or e.methodology = filter_methodology or e.methodology is null)
    and (filter_body_type is null or e.body_type = filter_body_type or e.body_type is null)
    and e.embedding is not null
  order by
    case
      when filter_methodology is null then 0
      when e.methodology = filter_methodology then 0
      else 1
    end,
    case
      when filter_body_type is null then 0
      when e.body_type = filter_body_type then 0
      else 1
    end,
    e.embedding <=> query_embedding
  limit match_count;
end;
$$;

create or replace function public.search_exercises_by_division(
  query_embedding extensions.vector(768),
  filter_division text default null,
  filter_body_type text default null,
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
  methodology text,
  body_type text,
  similarity float
)
language plpgsql
as $$
begin
  return query
  select *
  from public.search_exercises(
    query_embedding := query_embedding,
    filter_division := filter_division,
    filter_methodology := null,
    filter_body_type := filter_body_type,
    match_count := match_count
  );
end;
$$;
