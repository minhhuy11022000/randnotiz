-- Randnotiz: tests for two corrections per person per day (migrations 0011 and 0015).
--
-- Run like rls_test.sql. It passes when the script finishes without an error, and fails with
-- an error that starts with "Limit test failed:". Everything is rolled back.

begin;

insert into auth.users (id, email) values
  ('0000000a-0000-4000-8000-00000000000a', 'limit-test-a@example.com'),
  ('0000000b-0000-4000-8000-00000000000b', 'limit-test-b@example.com');

-- User A: today, an old entry and one far in the future. User B: today.
insert into public.entries (id, user_id, original_text, input_method, entry_date) values
  ('e0000001-0000-4000-8000-00000000000a', '0000000a-0000-4000-8000-00000000000a', 'Heute ich bin müde.', 'typed', (now() at time zone 'utc')::date),
  ('e0000002-0000-4000-8000-00000000000a', '0000000a-0000-4000-8000-00000000000a', 'Alt.', 'typed', (now() at time zone 'utc')::date - 2),
  ('e0000003-0000-4000-8000-00000000000a', '0000000a-0000-4000-8000-00000000000a', 'Neu.', 'typed', (now() at time zone 'utc')::date + 2),
  ('e0000001-0000-4000-8000-00000000000b', '0000000b-0000-4000-8000-00000000000b', 'Hallo.', 'typed', (now() at time zone 'utc')::date);

create function pg_temp.expect(p_actual text, p_expected text, p_what text) returns void language plpgsql as $$
begin
  if p_actual is distinct from p_expected then
    raise exception 'Limit test failed: % (expected %, got %)', p_what, p_expected, p_actual;
  end if;
end $$;

create function pg_temp.save(p_entry uuid, p_text text) returns boolean language sql as $$
  select public.save_correction(p_entry, (select updated_at from public.entries where id = p_entry), p_text,
    '[{"category":"Wortstellung","rule_id":"wortstellung.v2","original":"a","corrected":"b","explanation":"c"}]'::jsonb,
    '[{"category":"Wortstellung","rule_id":"wortstellung.v2","entry_error_count":1,"entry_word_count":4,
       "input_method":"typed","possible_stt_artifact":false,"transcript_edit_ratio":null,"prompt_version":"v3"}]'::jsonb)
$$;

do $$
declare
  a constant uuid := '0000000a-0000-4000-8000-00000000000a';
  b constant uuid := '0000000b-0000-4000-8000-00000000000b';
  a1 constant uuid := 'e0000001-0000-4000-8000-00000000000a';
  a2 constant uuid := 'e0000002-0000-4000-8000-00000000000a';
  a3 constant uuid := 'e0000003-0000-4000-8000-00000000000a';
  b1 constant uuid := 'e0000001-0000-4000-8000-00000000000b';
begin
  -- Only entries whose date is today somewhere on earth, so inventing dates gives no more turns.
  perform pg_temp.expect(public.claim_correction_turn(a, a2), 'not_today', 'claimed for an old entry');
  perform pg_temp.expect(public.claim_correction_turn(a, a3), 'not_today', 'claimed for a future entry');
  perform pg_temp.expect(public.claim_correction_turn(a, b1), 'not_today', 'claimed for someone else''s entry');

  -- One request at a time.
  perform pg_temp.expect(public.claim_correction_turn(a, a1), 'claimed', 'first claim');
  perform pg_temp.expect(public.claim_correction_turn(a, a1), 'in_progress', 'second claim while the first runs');

  -- A failed call gives the turn back.
  perform public.release_correction_turn(a, a1);
  perform pg_temp.expect(public.claim_correction_turn(a, a1), 'claimed', 'claim after a failure');

  -- A request that died without giving it back blocks for two minutes only.
  update public.correction_turns set claimed_at = now() - interval '3 minutes' where user_id = a;
  perform pg_temp.expect(public.claim_correction_turn(a, a1), 'claimed', 'claim after a dead request');

  -- Saving the same text again shows the stored correction and costs nothing.
  if not pg_temp.save(a1, 'Heute bin ich müde.') then raise exception 'Limit test failed: not saved'; end if;
  perform public.release_correction_turn(a, a1);
  perform pg_temp.expect(public.claim_correction_turn(a, a1), 'used', 'claim for a text that is already corrected');

  -- Editing keeps the correction, its events and the text it was made for, also when the
  -- app sends nulls.
  update public.entries
     set original_text = 'Heute bin ich sehr müde.', corrected_text = null, corrections = null, updated_at = now()
   where id = a1;
  if not exists (select 1 from public.entries where id = a1 and original_text = 'Heute bin ich sehr müde.'
                   and corrected_text = 'Heute bin ich müde.' and corrections is not null
                   and corrected_source = 'Heute ich bin müde.')
     or (select count(*) from public.error_events where entry_id = a1) <> 1 then
    raise exception 'Limit test failed: editing lost the correction';
  end if;

  -- The edited text can have the second correction. A failure doesn't use it up.
  perform pg_temp.expect(public.claim_correction_turn(a, a1), 'claimed', 'second correction');
  perform pg_temp.expect(public.claim_correction_turn(a, a1), 'in_progress', 'claim while the second runs');
  perform public.release_correction_turn(a, a1);
  perform pg_temp.expect(public.claim_correction_turn(a, a1), 'claimed', 'second correction after a failure');
  if not pg_temp.save(a1, 'Heute bin ich sehr müde!') then raise exception 'Limit test failed: second not saved'; end if;
  if not exists (select 1 from public.entries where id = a1 and corrected_text = 'Heute bin ich sehr müde!'
                   and corrected_source = 'Heute bin ich sehr müde.')
     or (select count(*) from public.error_events where entry_id = a1) <> 1 then
    raise exception 'Limit test failed: the second correction did not replace the first';
  end if;

  -- There is no third one.
  perform public.release_correction_turn(a, a1);
  update public.entries set original_text = 'Noch ein Text.', updated_at = now() where id = a1;
  perform pg_temp.expect(public.claim_correction_turn(a, a1), 'used', 'third correction');

  -- Deleting the entry and writing it again doesn't either.
  delete from public.entries where id = a1;
  insert into public.entries (id, user_id, original_text, input_method, entry_date)
  values (a1, a, 'Noch einmal.', 'typed', (now() at time zone 'utc')::date);
  perform pg_temp.expect(public.claim_correction_turn(a, a1), 'used', 'claim after deleting the entry');

  -- The next day starts fresh, and other people have their own turn.
  update public.correction_turns set day = day - 1 where user_id = a;
  perform pg_temp.expect(public.claim_correction_turn(a, a1), 'claimed', 'claim on the next day');
  perform pg_temp.expect(public.claim_correction_turn(b, b1), 'claimed', 'claim by another user');

  -- Failures are free, but not endless.
  for i in 2..10 loop
    perform public.release_correction_turn(b, b1);
    perform pg_temp.expect(public.claim_correction_turn(b, b1), 'claimed', 'claim ' || i);
  end loop;
  perform public.release_correction_turn(b, b1);
  perform pg_temp.expect(public.claim_correction_turn(b, b1), 'too_many_attempts', 'claim 11');
end $$;

-- The app can neither see nor touch the turns.
set local role authenticated;
set local request.jwt.claims = '{"sub":"0000000a-0000-4000-8000-00000000000a","role":"authenticated"}';
do $$
declare
  a constant uuid := '0000000a-0000-4000-8000-00000000000a';
  a1 constant uuid := 'e0000001-0000-4000-8000-00000000000a';
begin
  if (select count(*) from public.correction_turns) <> 0 then
    raise exception 'Limit test failed: a user can read correction_turns';
  end if;
  delete from public.correction_turns where user_id = a;
  begin
    perform public.claim_correction_turn(a, a1);
    raise exception 'Limit test failed: a user called claim_correction_turn';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.release_correction_turn(a, a1);
    raise exception 'Limit test failed: a user called release_correction_turn';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
do $$
begin
  if (select count(*) from public.correction_turns where user_id = '0000000a-0000-4000-8000-00000000000a') <> 2 then
    raise exception 'Limit test failed: a user deleted a turn';
  end if;
  raise notice 'All limit tests passed.';
end $$;

rollback;
