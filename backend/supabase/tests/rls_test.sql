-- Randnotiz: Row Level Security tests (development plan section 4.2).
--
-- What it checks:
--   * A signed-in user can read and change only their own rows in
--     entries, error_events and profiles.
--   * A user cannot write rows that belong to someone else.
--   * error_events cannot be inserted, updated or deleted by the client.
--     Only the correct-entry Edge Function writes them (migration 0003).
--   * ai_call_logs and prompt_versions are invisible to the client, and the
--     client cannot call save_correction().
--   * A request without sign-in (anon) sees and writes nothing.
--
-- How to run:
--   * Supabase dashboard: paste this whole file into the SQL Editor and run it.
--   * Command line: psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f backend/supabase/tests/rls_test.sql
--
-- Result:
--   * Pass: the script finishes without an error ("Success. No rows returned").
--   * Fail: the script stops with an error that starts with "RLS test failed:".
--
-- Everything runs in one transaction that ends with ROLLBACK, so the test users
-- and rows are never saved. Run it after every new migration.

begin;

-- ---------------------------------------------------------------------------
-- Setup, as the database owner (RLS does not apply here).
-- User A: 0000000a-...   User B: 0000000b-...
-- ---------------------------------------------------------------------------

insert into auth.users (id, email) values
  ('0000000a-0000-4000-8000-00000000000a', 'rls-test-a@example.com'),
  ('0000000b-0000-4000-8000-00000000000b', 'rls-test-b@example.com');

-- Migration 0002 should have created both profiles.
do $$
begin
  if (select count(*) from public.profiles
      where user_id in ('0000000a-0000-4000-8000-00000000000a',
                        '0000000b-0000-4000-8000-00000000000b')) <> 2 then
    raise exception 'RLS test failed: sign-up trigger did not create both profiles';
  end if;
end $$;

insert into public.entries (id, user_id, original_text, input_method, entry_date) values
  ('e000000a-0000-4000-8000-00000000000a', '0000000a-0000-4000-8000-00000000000a',
   'Heute war ich im Park.', 'typed', '2026-01-01'),
  ('e000000b-0000-4000-8000-00000000000b', '0000000b-0000-4000-8000-00000000000b',
   'Ich habe Kaffee getrunken.', 'typed', '2026-01-01');

insert into public.error_events
  (id, user_id, entry_id, category, rule_id, entry_error_count, entry_word_count,
   input_method, prompt_version) values
  ('f000000a-0000-4000-8000-00000000000a', '0000000a-0000-4000-8000-00000000000a',
   'e000000a-0000-4000-8000-00000000000a', 'Kasus', 'test', 1, 5, 'typed', 'test'),
  ('f000000b-0000-4000-8000-00000000000b', '0000000b-0000-4000-8000-00000000000b',
   'e000000b-0000-4000-8000-00000000000b', 'Kasus', 'test', 1, 4, 'typed', 'test');

-- ---------------------------------------------------------------------------
-- As user A (signed in).
-- ---------------------------------------------------------------------------

set local role authenticated;
set local request.jwt.claims = '{"sub":"0000000a-0000-4000-8000-00000000000a","role":"authenticated"}';

do $$
declare
  a constant uuid := '0000000a-0000-4000-8000-00000000000a';
  b constant uuid := '0000000b-0000-4000-8000-00000000000b';
  n int;
begin
  -- Reading: only own rows are visible.
  if (select count(*) from public.entries where user_id = b) <> 0 then
    raise exception 'RLS test failed: user A can read user B''s entries';
  end if;
  if (select count(*) from public.entries where user_id = a) <> 1 then
    raise exception 'RLS test failed: user A cannot read own entry';
  end if;
  if (select count(*) from public.error_events where user_id = b) <> 0 then
    raise exception 'RLS test failed: user A can read user B''s error events';
  end if;
  if (select count(*) from public.error_events where user_id = a) <> 1 then
    raise exception 'RLS test failed: user A cannot read own error event';
  end if;
  if (select count(*) from public.profiles where user_id = b) <> 0 then
    raise exception 'RLS test failed: user A can read user B''s profile';
  end if;
  if (select count(*) from public.profiles where user_id = a) <> 1 then
    raise exception 'RLS test failed: user A cannot read own profile';
  end if;

  -- Changing B's rows: RLS hides them, so nothing is affected.
  update public.entries set original_text = 'hacked' where user_id = b;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'RLS test failed: user A updated user B''s entry'; end if;

  delete from public.entries where user_id = b;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'RLS test failed: user A deleted user B''s entry'; end if;

  update public.profiles set timezone = 'Asia/Saigon' where user_id = b;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'RLS test failed: user A updated user B''s profile'; end if;

  delete from public.profiles where user_id = b;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'RLS test failed: user A deleted user B''s profile'; end if;

  delete from public.error_events where user_id = b;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'RLS test failed: user A deleted user B''s error event'; end if;

  -- error_events are tamper-resistant: no client update or delete, even on own rows.
  update public.error_events set category = 'changed' where user_id = a;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'RLS test failed: user A updated own error event'; end if;

  delete from public.error_events where user_id = a;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'RLS test failed: user A deleted own error event'; end if;

  -- Writing rows that belong to B must be rejected.
  begin
    insert into public.entries (user_id, original_text, input_method, entry_date)
    values (b, 'fake', 'typed', '2026-01-02');
    raise exception 'RLS test failed: user A inserted an entry for user B';
  exception when insufficient_privilege then null;
  end;

  begin
    insert into public.error_events
      (user_id, entry_id, category, rule_id, entry_error_count, entry_word_count,
       input_method, prompt_version)
    values (b, 'e000000a-0000-4000-8000-00000000000a', 'Kasus', 'test', 1, 1, 'typed', 'test');
    raise exception 'RLS test failed: user A inserted an error event for user B';
  exception when insufficient_privilege then null;
  end;

  begin
    update public.entries set user_id = b where user_id = a;
    raise exception 'RLS test failed: user A moved own entry to user B';
  exception when insufficient_privilege then null;
  end;

  -- Since migration 0003 only the Edge Function writes error events, even own ones.
  begin
    insert into public.error_events
      (user_id, entry_id, category, rule_id, entry_error_count, entry_word_count,
       input_method, prompt_version)
    values (a, 'e000000a-0000-4000-8000-00000000000a', 'Kasus', 'fake', 1, 1, 'typed', 'test');
    raise exception 'RLS test failed: user A inserted own error event';
  exception when insufficient_privilege then null;
  end;

  -- Server-only tables: nothing visible, nothing writable.
  if (select count(*) from public.prompt_versions) <> 0 then
    raise exception 'RLS test failed: user A can read prompt_versions';
  end if;
  if (select count(*) from public.ai_call_logs) <> 0 then
    raise exception 'RLS test failed: user A can read ai_call_logs';
  end if;
  begin
    insert into public.ai_call_logs (function_name, provider, model, attempt, latency_ms, validation_result)
    values ('fake', 'fake', 'fake', 1, 1, 'valid');
    raise exception 'RLS test failed: user A inserted an ai_call_logs row';
  exception when insufficient_privilege then null;
  end;

  begin
    perform public.save_correction(
      'e000000a-0000-4000-8000-00000000000a', now(), 'fake', '[]'::jsonb, '[]'::jsonb);
    raise exception 'RLS test failed: user A called save_correction';
  exception when insufficient_privilege then null;
  end;

  -- Sanity check: A can still change own data, so the tests above are not empty.
  update public.entries set original_text = 'Heute war ich im Garten.' where user_id = a;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'RLS test failed: user A cannot update own entry'; end if;

  update public.profiles set timezone = 'Asia/Saigon' where user_id = a;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'RLS test failed: user A cannot update own profile'; end if;
end $$;

-- ---------------------------------------------------------------------------
-- Not signed in (anon).
-- ---------------------------------------------------------------------------

set local role anon;
set local request.jwt.claims = '{"role":"anon"}';

do $$
begin
  if (select count(*) from public.entries) <> 0 then
    raise exception 'RLS test failed: anon can read entries';
  end if;
  if (select count(*) from public.error_events) <> 0 then
    raise exception 'RLS test failed: anon can read error events';
  end if;
  if (select count(*) from public.profiles) <> 0 then
    raise exception 'RLS test failed: anon can read profiles';
  end if;

  begin
    insert into public.entries (user_id, original_text, input_method, entry_date)
    values ('0000000a-0000-4000-8000-00000000000a', 'fake', 'typed', '2026-01-03');
    raise exception 'RLS test failed: anon inserted an entry';
  exception when insufficient_privilege then null;
  end;
end $$;

-- ---------------------------------------------------------------------------
-- Back as the database owner: B's data is untouched.
-- ---------------------------------------------------------------------------

reset role;

do $$
begin
  if (select original_text from public.entries
      where id = 'e000000b-0000-4000-8000-00000000000b') <> 'Ich habe Kaffee getrunken.' then
    raise exception 'RLS test failed: user B''s entry was changed';
  end if;
  if (select timezone from public.profiles
      where user_id = '0000000b-0000-4000-8000-00000000000b') <> 'UTC' then
    raise exception 'RLS test failed: user B''s profile was changed';
  end if;
  if (select count(*) from public.error_events
      where user_id = '0000000b-0000-4000-8000-00000000000b') <> 1 then
    raise exception 'RLS test failed: user B''s error event was deleted';
  end if;
  if (select count(*) from public.ai_call_logs) <> 0 then
    raise exception 'RLS test failed: a client wrote ai_call_logs';
  end if;

  -- save_correction(), as the Edge Function would call it.
  -- A stale updated_at changes nothing.
  if public.save_correction('e000000a-0000-4000-8000-00000000000a', '2000-01-01',
       'stale', '[]'::jsonb, '[]'::jsonb) then
    raise exception 'RLS test failed: save_correction accepted a stale updated_at';
  end if;
  -- The current updated_at stores the correction and replaces the error events.
  if not public.save_correction(
       'e000000a-0000-4000-8000-00000000000a',
       (select updated_at from public.entries where id = 'e000000a-0000-4000-8000-00000000000a'),
       'Heute war ich im Garten!',
       '[{"category":"other","rule_id":"x","original":".","corrected":"!","explanation":"x"}]'::jsonb,
       '[{"category":"Genus","rule_id":"genus.test","entry_error_count":2,"entry_word_count":5,
          "input_method":"typed","possible_stt_artifact":false,"transcript_edit_ratio":null,
          "prompt_version":"v1"},
         {"category":"Kasus","rule_id":"kasus.test","entry_error_count":2,"entry_word_count":5,
          "input_method":"typed","possible_stt_artifact":false,"transcript_edit_ratio":null,
          "prompt_version":"v1"}]'::jsonb) then
    raise exception 'RLS test failed: save_correction rejected a current updated_at';
  end if;
  if (select corrected_text from public.entries
      where id = 'e000000a-0000-4000-8000-00000000000a') <> 'Heute war ich im Garten!' then
    raise exception 'RLS test failed: save_correction did not store corrected_text';
  end if;
  if (select count(*) from public.error_events
      where entry_id = 'e000000a-0000-4000-8000-00000000000a') <> 2
     or exists (select 1 from public.error_events
                where entry_id = 'e000000a-0000-4000-8000-00000000000a' and rule_id = 'test') then
    raise exception 'RLS test failed: save_correction did not replace the error events';
  end if;

  -- Changing the text keeps the stored correction and its error events (migration 0011).
  update public.entries set original_text = 'Neuer Text.', corrected_text = null, corrections = null
   where id = 'e000000a-0000-4000-8000-00000000000a';
  if not exists (select 1 from public.entries
                 where id = 'e000000a-0000-4000-8000-00000000000a'
                   and corrected_text = 'Heute war ich im Garten!' and corrections is not null)
     or (select count(*) from public.error_events
         where entry_id = 'e000000a-0000-4000-8000-00000000000a') <> 2 then
    raise exception 'RLS test failed: new entry text lost the correction';
  end if;
  raise notice 'All RLS tests passed.';
end $$;

rollback;
