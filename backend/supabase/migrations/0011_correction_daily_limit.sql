-- Randnotiz: one correction per person per day.
-- Migrations are append-only. Never edit this file after it has run on a shared environment.
--
-- * correction_turns: who used which day's correction. Server only.
-- * claim_correction_turn(), release_correction_turn(): called by the correct-entry Edge
--   Function before the AI call, and after one that failed.
-- * save_correction() marks the turn as used, together with storing the correction.
-- * An edit no longer clears the correction, because the user can't get a new one that day.
--   entries.corrected_source keeps the text the correction was made for.
--
-- Run this before deploying the matching correct-entry. The older function keeps working
-- with it, without the limit.

-- ---------------------------------------------------------------------------
-- correction_turns
-- ---------------------------------------------------------------------------

create table public.correction_turns (
  user_id uuid not null references auth.users(id) on delete cascade,
  -- The entry's entry_date, so the day follows the user's own time zone.
  day date not null,
  -- No foreign key: deleting the entry must not give the turn back.
  entry_id uuid not null,
  -- When the running request started, or null when none is running.
  claimed_at timestamptz,
  attempts int not null default 1,
  -- When a correction was stored. The turn is used up from then on.
  completed_at timestamptz,
  primary key (user_id, day)
);

alter table public.correction_turns enable row level security;
-- No policies: only the service role reads and writes it.

-- Takes the turn for the entry's day. Atomic, so parallel requests can't both get it. Returns:
--   claimed            go ahead
--   used               that day's correction was made
--   in_progress        another request is running
--   too_many_attempts  10 requests failed that day; stops endless retries on our AI account
--   not_today          the entry's date isn't today in any time zone, or it isn't the user's.
--                      Entry dates come from the app, so without this check invented dates
--                      would give more turns.
create function public.claim_correction_turn(p_user_id uuid, p_entry_id uuid)
returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_utc constant timestamp := now() at time zone 'utc';
  v_day date;
  v_turn public.correction_turns;
begin
  select entry_date into v_day from public.entries where id = p_entry_id and user_id = p_user_id;

  -- Time zones run from UTC-12 to UTC+14.
  if v_day is null
     or v_day < (v_utc - interval '12 hours')::date
     or v_day > (v_utc + interval '14 hours')::date then
    return 'not_today';
  end if;

  insert into public.correction_turns as t (user_id, day, entry_id, claimed_at)
  values (p_user_id, v_day, p_entry_id, now())
  on conflict (user_id, day) do update
     set entry_id = excluded.entry_id, claimed_at = excluded.claimed_at, attempts = t.attempts + 1
   where t.completed_at is null
     and t.attempts < 10
     -- Two AI calls take 50 seconds at most. An older claim belongs to a request that died.
     and (t.claimed_at is null or t.claimed_at < now() - interval '2 minutes');
  if found then
    return 'claimed';
  end if;

  select * into v_turn from public.correction_turns where user_id = p_user_id and day = v_day;
  return case
    when v_turn.completed_at is not null then 'used'
    when v_turn.claimed_at >= now() - interval '2 minutes' then 'in_progress'
    else 'too_many_attempts'
  end;
end;
$$;

-- Gives the turn back when no correction was stored.
create function public.release_correction_turn(p_user_id uuid, p_entry_id uuid)
returns void
language sql
security invoker
set search_path = ''
as $$
  update public.correction_turns
     set claimed_at = null
   where user_id = p_user_id and entry_id = p_entry_id and completed_at is null;
$$;

revoke execute on function public.claim_correction_turn(uuid, uuid) from public, anon, authenticated;
revoke execute on function public.release_correction_turn(uuid, uuid) from public, anon, authenticated;
grant execute on function public.claim_correction_turn(uuid, uuid) to service_role;
grant execute on function public.release_correction_turn(uuid, uuid) to service_role;

-- ---------------------------------------------------------------------------
-- entries: an edit keeps the correction
-- ---------------------------------------------------------------------------

-- The text the stored correction was made for. Differs from original_text after an edit.
alter table public.entries add column corrected_source text;
update public.entries set corrected_source = original_text where corrections is not null;

drop trigger entries_clear_stale_correction on public.entries;
drop function public.clear_stale_correction();

-- App builds from before this migration send nulls with every save. Ignore them.
create function public.keep_correction()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.corrected_text := old.corrected_text;
  new.corrections := old.corrections;
  new.corrected_source := old.corrected_source;
  return new;
end;
$$;

revoke execute on function public.keep_correction() from public, anon, authenticated;

create trigger entries_keep_correction
  before update on public.entries
  for each row
  when (old.corrections is not null and new.corrections is null)
  execute function public.keep_correction();

-- ---------------------------------------------------------------------------
-- save_correction()
-- ---------------------------------------------------------------------------

-- As in migration 0003, and it also stores corrected_source and uses up the turn.
create or replace function public.save_correction(
  p_entry_id uuid,
  p_expected_updated_at timestamptz,
  p_corrected_text text,
  p_corrections jsonb,
  p_events jsonb
)
returns boolean
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_user_id uuid;
begin
  update public.entries
     set corrected_text = p_corrected_text,
         corrections = p_corrections,
         corrected_source = original_text
   where id = p_entry_id
     and updated_at = p_expected_updated_at
  returning user_id into v_user_id;

  if v_user_id is null then
    return false;
  end if;

  update public.correction_turns
     set completed_at = now()
   where user_id = v_user_id and entry_id = p_entry_id
     and claimed_at is not null and completed_at is null;

  delete from public.error_events where entry_id = p_entry_id;

  insert into public.error_events
    (user_id, entry_id, category, rule_id, entry_error_count, entry_word_count,
     input_method, possible_stt_artifact, transcript_edit_ratio, prompt_version)
  select v_user_id, p_entry_id, e.category, e.rule_id, e.entry_error_count, e.entry_word_count,
         e.input_method, e.possible_stt_artifact, e.transcript_edit_ratio, e.prompt_version
    from jsonb_to_recordset(p_events) as e(
      category text,
      rule_id text,
      entry_error_count int,
      entry_word_count int,
      input_method text,
      possible_stt_artifact boolean,
      transcript_edit_ratio real,
      prompt_version text
    );

  return true;
end;
$$;
