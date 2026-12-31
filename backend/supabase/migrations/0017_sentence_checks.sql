-- Randnotiz: the daily limit for "Write sentences" in the Practice tab.
-- Migrations are append-only. Never edit this file after it has run on a shared environment.
--
-- The check-sentences Edge Function checks up to 5 sentences in one AI call. Only the number
-- of checks is stored here. The words and the sentences are never stored on the server.
--
-- Run this before deploying check-sentences.

-- To change the limit, replace this function in a new migration. No new deploy is needed.
create function public.sentence_check_daily_limit()
returns int
language sql
immutable
set search_path = ''
as $$ select 3 $$;

create table public.sentence_check_turns (
  user_id uuid not null references auth.users(id) on delete cascade,
  -- The day on the user's device, so it follows their own time zone.
  day date not null,
  checks_made int not null default 0,
  -- Every request of the day, also the failed ones.
  attempts int not null default 1,
  -- When the running request started, or null when none is running.
  claimed_at timestamptz,
  primary key (user_id, day)
);

alter table public.sentence_check_turns enable row level security;
-- No policies: the app only sees sentence_checks_left().
revoke all on public.sentence_check_turns from anon, authenticated;
grant all on public.sentence_check_turns to service_role;

-- Takes one of the day's checks. Atomic, so parallel requests can't both get the last one. Returns:
--   claimed            go ahead
--   used               the day's checks were made
--   in_progress        another request is running
--   too_many_attempts  10 requests failed that day; stops endless retries on our AI account
--   not_today          the date isn't today in any time zone, so invented dates give no more checks
create function public.claim_sentence_check(p_user_id uuid, p_day date)
returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_limit constant int := public.sentence_check_daily_limit();
  v_utc constant timestamp := now() at time zone 'utc';
  v_turn public.sentence_check_turns;
begin
  -- Time zones run from UTC-12 to UTC+14.
  if p_day is null
     or p_day < (v_utc - interval '12 hours')::date
     or p_day > (v_utc + interval '14 hours')::date then
    return 'not_today';
  end if;

  insert into public.sentence_check_turns as t (user_id, day, claimed_at)
  values (p_user_id, p_day, now())
  on conflict (user_id, day) do update
     set claimed_at = excluded.claimed_at, attempts = t.attempts + 1
   where t.checks_made < v_limit
     and t.attempts - t.checks_made < 10
     -- Two AI calls take 50 seconds at most. An older claim belongs to a request that died.
     and (t.claimed_at is null or t.claimed_at < now() - interval '2 minutes');
  if found then
    return 'claimed';
  end if;

  select * into v_turn from public.sentence_check_turns where user_id = p_user_id and day = p_day;
  return case
    when v_turn.checks_made >= v_limit then 'used'
    when v_turn.claimed_at >= now() - interval '2 minutes' then 'in_progress'
    else 'too_many_attempts'
  end;
end;
$$;

-- Ends a claim. A failed request doesn't use up a check.
create function public.finish_sentence_check(p_user_id uuid, p_day date, p_checked boolean)
returns void
language sql
security invoker
set search_path = ''
as $$
  update public.sentence_check_turns
     set checks_made = checks_made + p_checked::int, claimed_at = null
   where user_id = p_user_id and day = p_day and claimed_at is not null;
$$;

-- How many checks the signed-in user has left on that day, so nobody writes five sentences
-- for nothing. claim_sentence_check() has the final say.
create function public.sentence_checks_left(p_day date)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(public.sentence_check_daily_limit() - coalesce(
    (select checks_made from public.sentence_check_turns where user_id = auth.uid() and day = p_day), 0), 0);
$$;

revoke execute on function public.sentence_check_daily_limit() from public, anon, authenticated;
revoke execute on function public.claim_sentence_check(uuid, date) from public, anon, authenticated;
revoke execute on function public.finish_sentence_check(uuid, date, boolean) from public, anon, authenticated;
revoke execute on function public.sentence_checks_left(date) from public, anon;
grant execute on function public.sentence_check_daily_limit() to service_role;
grant execute on function public.claim_sentence_check(uuid, date) to service_role;
grant execute on function public.finish_sentence_check(uuid, date, boolean) to service_role;
grant execute on function public.sentence_checks_left(date) to authenticated;
