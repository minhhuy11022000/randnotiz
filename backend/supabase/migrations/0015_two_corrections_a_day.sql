-- Randnotiz: two corrections per person per day instead of one (migration 0011).
-- Migrations are append-only. Never edit this file after it has run on a shared environment.
--
-- * correction_turns counts the day's corrections. completed_at is gone.
-- * Asking again for a text that is already corrected costs nothing. It answers 'used',
--   and the app then shows the stored correction.
--
-- The correct-entry function calls the same functions as before, so it needs no new deploy.

alter table public.correction_turns add column corrections_made int not null default 0;
update public.correction_turns set corrections_made = 1, claimed_at = null where completed_at is not null;
alter table public.correction_turns drop column completed_at;

-- Takes a turn for the entry's day. Atomic, so parallel requests can't both get it. Returns:
--   claimed            go ahead
--   used               both corrections were made, or this text already has one
--   in_progress        another request is running
--   too_many_attempts  10 requests failed that day; stops endless retries on our AI account
--   not_today          the entry's date isn't today in any time zone, or it isn't the user's.
--                      Entry dates come from the app, so without this check invented dates
--                      would give more turns.
create or replace function public.claim_correction_turn(p_user_id uuid, p_entry_id uuid)
returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
  c_daily_limit constant int := 2;
  v_utc constant timestamp := now() at time zone 'utc';
  v_day date;
  v_is_corrected boolean;
  v_turn public.correction_turns;
begin
  select entry_date, corrections is not null and corrected_source is not distinct from original_text
    into v_day, v_is_corrected
    from public.entries where id = p_entry_id and user_id = p_user_id;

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
   where t.corrections_made < c_daily_limit
     and not (t.corrections_made > 0 and v_is_corrected)
     and t.attempts - t.corrections_made < 10
     -- Two AI calls take 50 seconds at most. An older claim belongs to a request that died.
     and (t.claimed_at is null or t.claimed_at < now() - interval '2 minutes');
  if found then
    return 'claimed';
  end if;

  select * into v_turn from public.correction_turns where user_id = p_user_id and day = v_day;
  return case
    when v_turn.corrections_made >= c_daily_limit
      or (v_turn.corrections_made > 0 and v_is_corrected) then 'used'
    when v_turn.claimed_at >= now() - interval '2 minutes' then 'in_progress'
    else 'too_many_attempts'
  end;
end;
$$;

-- Gives the turn back when no correction was stored.
create or replace function public.release_correction_turn(p_user_id uuid, p_entry_id uuid)
returns void
language sql
security invoker
set search_path = ''
as $$
  update public.correction_turns
     set claimed_at = null
   where user_id = p_user_id and entry_id = p_entry_id;
$$;

-- As in migration 0011, and it counts the correction instead of closing the day.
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
     set corrections_made = corrections_made + 1, claimed_at = null
   where user_id = v_user_id and entry_id = p_entry_id and claimed_at is not null;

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
