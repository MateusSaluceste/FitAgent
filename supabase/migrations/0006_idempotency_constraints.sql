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
