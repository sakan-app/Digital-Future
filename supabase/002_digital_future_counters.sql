-- Digital-Future: atomic daily counters for the letter API (per visitor and site-wide).
-- KV counters can be beaten by parallel requests; these use a row lock, so they can't.
-- Additive only. Run once in the Supabase SQL editor of the shared project.

create table if not exists digital_future.daily_counters (
  key text not null check (length(key) between 1 and 200),
  day date not null,
  used integer not null default 0 check (used >= 0),
  primary key (key, day)
);
alter table digital_future.daily_counters enable row level security;
-- No policies: only the server (service role) reads or writes this table.

-- Takes one unit from each counter in p_keys (with its limit in p_limits) for today, all or nothing.
-- Returns the key that is full, or null when every counter had room and was increased.
create or replace function public.df_take_counters(p_keys text[], p_limits integer[])
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  today date := (now() at time zone 'Europe/Berlin')::date;
  i integer;
  current_count integer;
begin
  if p_keys is null or p_limits is null or cardinality(p_keys) <> cardinality(p_limits) or cardinality(p_keys) > 5 then
    raise exception 'bad arguments';
  end if;

  -- Lock in a fixed (sorted) order so parallel calls can't deadlock.
  for i in select t.n::integer from unnest(p_keys) with ordinality as t(k, n) order by t.k loop
    insert into digital_future.daily_counters (key, day, used)
    values (p_keys[i], today, 0)
    on conflict (key, day) do nothing;
    select used into current_count
    from digital_future.daily_counters
    where key = p_keys[i] and day = today
    for update;
    if current_count >= p_limits[i] then
      return p_keys[i];
    end if;
  end loop;

  update digital_future.daily_counters
  set used = used + 1
  where day = today and key = any (p_keys);

  delete from digital_future.daily_counters where day < today - 7;
  return null;
end;
$$;

revoke all on function public.df_take_counters(text[], integer[]) from public, anon, authenticated;
grant execute on function public.df_take_counters(text[], integer[]) to service_role;
