-- Digital-Future: count explained letters per account per month.
-- Additive only: a new schema, one table and one function. Nothing existing is changed.
-- Run once in the Supabase SQL editor of the shared project.

create schema if not exists digital_future;
revoke all on schema digital_future from public, anon, authenticated;

create table if not exists digital_future.letter_usage (
  user_id uuid not null references auth.users (id) on delete cascade,
  month text not null check (month ~ '^\d{4}-\d{2}$'),
  letters integer not null default 0 check (letters >= 0),
  updated_at timestamptz not null default now(),
  primary key (user_id, month)
);
alter table digital_future.letter_usage enable row level security;
-- No policies: only the server (service role) reads or writes this table.

-- Counts one letter for the user if they are under the monthly limit.
-- Returns whether it was allowed and how many letters the user has used this month.
create or replace function public.df_take_letter(p_user_id uuid, p_limit integer)
returns table (allowed boolean, used integer)
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_month text := to_char(now() at time zone 'Europe/Berlin', 'YYYY-MM');
  current_used integer;
begin
  insert into digital_future.letter_usage (user_id, month, letters)
  values (p_user_id, current_month, 0)
  on conflict (user_id, month) do nothing;

  select letters into current_used
  from digital_future.letter_usage
  where user_id = p_user_id and month = current_month
  for update;

  if current_used >= p_limit then
    return query select false, current_used;
    return;
  end if;

  update digital_future.letter_usage
  set letters = letters + 1, updated_at = now()
  where user_id = p_user_id and month = current_month;

  return query select true, current_used + 1;
end;
$$;

revoke all on function public.df_take_letter(uuid, integer) from public, anon, authenticated;
grant execute on function public.df_take_letter(uuid, integer) to service_role;
