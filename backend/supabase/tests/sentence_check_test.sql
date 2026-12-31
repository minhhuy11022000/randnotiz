-- Randnotiz: tests for the daily limit of sentence checks (migration 0017).
--
-- Run like rls_test.sql. It passes when the script finishes without an error, and fails with
-- an error that starts with "Sentence test failed:". Everything is rolled back.

begin;

insert into auth.users (id, email) values
  ('0000000a-0000-4000-8000-00000000000a', 'sentence-test-a@example.com'),
  ('0000000b-0000-4000-8000-00000000000b', 'sentence-test-b@example.com');

create function pg_temp.expect(p_actual text, p_expected text, p_what text) returns void language plpgsql as $$
begin
  if p_actual is distinct from p_expected then
    raise exception 'Sentence test failed: % (expected %, got %)', p_what, p_expected, p_actual;
  end if;
end $$;

do $$
declare
  a constant uuid := '0000000a-0000-4000-8000-00000000000a';
  b constant uuid := '0000000b-0000-4000-8000-00000000000b';
  today constant date := (now() at time zone 'utc')::date;
begin
  perform pg_temp.expect(public.claim_sentence_check(a, today - 2), 'not_today', 'old day');
  perform pg_temp.expect(public.claim_sentence_check(a, today + 2), 'not_today', 'future day');
  perform pg_temp.expect(public.claim_sentence_check(a, null), 'not_today', 'no day');

  perform pg_temp.expect(public.claim_sentence_check(a, today), 'claimed', 'first');
  perform pg_temp.expect(public.claim_sentence_check(a, today), 'in_progress', 'parallel');
  -- A failed check costs nothing.
  perform public.finish_sentence_check(a, today, false);
  for i in 1..3 loop
    perform pg_temp.expect(public.claim_sentence_check(a, today), 'claimed', 'check ' || i);
    perform public.finish_sentence_check(a, today, true);
    -- Finishing twice counts once.
    perform public.finish_sentence_check(a, today, true);
  end loop;
  perform pg_temp.expect(public.claim_sentence_check(a, today), 'used', 'fourth check');

  -- Another person has their own checks, and a dead claim runs out.
  perform pg_temp.expect(public.claim_sentence_check(b, today), 'claimed', 'other person');
  update public.sentence_check_turns set claimed_at = now() - interval '3 minutes' where user_id = b;
  perform pg_temp.expect(public.claim_sentence_check(b, today), 'claimed', 'after a dead claim');
  perform public.finish_sentence_check(b, today, false);
  update public.sentence_check_turns set attempts = 10 where user_id = b;
  perform pg_temp.expect(public.claim_sentence_check(b, today), 'too_many_attempts', 'ten failures');
end $$;

-- What the app may do.
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"0000000a-0000-4000-8000-00000000000a","role":"authenticated"}', true),
       set_config('request.jwt.claim.sub', '0000000a-0000-4000-8000-00000000000a', true);
do $$
declare
  today constant date := (now() at time zone 'utc')::date;
begin
  perform pg_temp.expect(public.sentence_checks_left(today)::text, '0', 'left after three');
  perform pg_temp.expect(public.sentence_checks_left(today + 1)::text, '3', 'left on a new day');
  begin
    perform public.finish_sentence_check('0000000a-0000-4000-8000-00000000000a', today, false);
    raise exception 'Sentence test failed: the app can finish checks';
  exception when insufficient_privilege then null;
  end;
  begin
    delete from public.sentence_check_turns;
    raise exception 'Sentence test failed: the app can delete turns';
  exception when insufficient_privilege then null;
  end;
end $$;

rollback;
