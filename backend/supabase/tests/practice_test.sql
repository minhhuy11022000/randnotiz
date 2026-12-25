-- Randnotiz: tests for the Practice tab (migrations 0006 to 0016).
--
-- Run like rls_test.sql. It passes when the script finishes without an error, and fails with
-- an error that starts with "Practice test failed:". Everything is rolled back.

begin;

insert into auth.users (id, email) values
  ('0000000a-0000-4000-8000-00000000000a', 'practice-test-a@example.com'),
  ('0000000b-0000-4000-8000-00000000000b', 'practice-test-b@example.com');

-- User A made two mistakes with "mit" and one with a two-way preposition.
insert into public.entries (id, user_id, original_text, input_method, entry_date) values
  ('e0000001-0000-4000-8000-00000000000a', '0000000a-0000-4000-8000-00000000000a', 'x', 'typed', '2026-01-01'),
  ('e0000002-0000-4000-8000-00000000000a', '0000000a-0000-4000-8000-00000000000a', 'y', 'typed', '2026-01-02');
insert into public.error_events
  (user_id, entry_id, category, rule_id, entry_error_count, entry_word_count, input_method, prompt_version, created_at)
values
  ('0000000a-0000-4000-8000-00000000000a', 'e0000001-0000-4000-8000-00000000000a', 'Kasus', 'kasus.dativ.mit', 1, 5, 'typed', 't', now()),
  ('0000000a-0000-4000-8000-00000000000a', 'e0000001-0000-4000-8000-00000000000a', 'Kasus', 'kasus.dativ.praeposition', 1, 5, 'typed', 't', now()),
  ('0000000a-0000-4000-8000-00000000000a', 'e0000002-0000-4000-8000-00000000000a', 'Kasus', 'kasus.dativ.mit', 1, 5, 'typed', 't', now()),
  ('0000000a-0000-4000-8000-00000000000a', 'e0000002-0000-4000-8000-00000000000a', 'Kasus', 'kasus.wechselpraeposition', 1, 5, 'typed', 't', now()),
  ('0000000a-0000-4000-8000-00000000000a', 'e0000002-0000-4000-8000-00000000000a', 'Kasus', 'kasus.genitiv', 1, 5, 'typed', 't', now() - interval '31 days');

-- Only the questions made here count for the small-bank tests.
create temporary table seeded on commit drop as select id from public.practice_questions;
do $$
begin
  if (select count(*) from seeded) <> 682 then
    raise exception 'Practice test failed: expected 682 questions in the three banks';
  end if;
  if exists (select 1 from public.practice_questions group by topic, level having count(*) < 20) then
    raise exception 'Practice test failed: a topic and level has fewer than 20 questions';
  end if;
end $$;

set local role authenticated;
set local request.jwt.claims = '{"sub":"0000000a-0000-4000-8000-00000000000a","role":"authenticated"}';

do $$
declare
  a constant uuid := '0000000a-0000-4000-8000-00000000000a';
  b constant uuid := '0000000b-0000-4000-8000-00000000000b';
  v_ids uuid[];
  v_missed uuid;
  v_reported uuid;
  v_answer constant uuid := 'a0000001-0000-4000-8000-00000000000a';
  o record;
  n int;
begin
  -- A fresh user gets 10 new questions of the topic at their level.
  select array_agg(id) into v_ids from public.get_practice_round('verb_dative', 'B1');
  if cardinality(v_ids) <> 10 then raise exception 'Practice test failed: % questions, not 10', cardinality(v_ids); end if;
  if exists (select 1 from public.practice_questions where id = any (v_ids) and (topic, level) <> ('verb_dative', 'B1')) then
    raise exception 'Practice test failed: a fresh round left its topic or level';
  end if;

  -- A topic that is not open yet has no questions.
  if (select count(*) from public.get_practice_round('case_genitive', 'A2')) <> 0 then
    raise exception 'Practice test failed: genitive questions at A2';
  end if;
  if (select count(*) from public.get_practice_round('noun_preposition', 'A2')) <> 0
     or (select count(*) from public.get_practice_round('noun_preposition', 'B1')) <> 10 then
    raise exception 'Practice test failed: the noun topic does not open at B1';
  end if;
  if (select count(*) from public.get_practice_round('mixed', 'C1')) <> 0 then
    raise exception 'Practice test failed: an unknown level has questions';
  end if;

  -- Mixed: half for the two journal topics, the rest from every open topic.
  select count(*) filter (where topic in ('case_dative', 'case_two_way')) as focus, count(distinct topic) as topics
    into o from public.get_practice_round('mixed', 'B1');
  if o.focus < 5 or o.topics < 5 then
    raise exception 'Practice test failed: mixed round has % focus questions and % topics', o.focus, o.topics;
  end if;

  -- Answers: a resend is ignored.
  v_missed := v_ids[1];
  for i in 1..2 loop
    insert into public.practice_answers
      (id, user_id, question_id, round_id, chosen_preposition, chosen_determiner, preposition_correct, determiner_correct)
    values (v_answer, a, v_missed, gen_random_uuid(), 'x', 'x', false, true)
    on conflict (id) do nothing;
  end loop;
  if (select count(*) from public.practice_answers) <> 1 then
    raise exception 'Practice test failed: a resent answer was stored twice';
  end if;

  -- A missed question comes back in the next round, every time.
  for i in 1..5 loop
    if not exists (select 1 from public.get_practice_round('verb_dative', 'B1') where id = v_missed) then
      raise exception 'Practice test failed: a missed question did not come back';
    end if;
  end loop;

  -- One right answer soon after: it rests for 24 hours.
  insert into public.practice_answers
    (id, user_id, question_id, round_id, chosen_preposition, chosen_determiner, preposition_correct, determiner_correct, is_retry, answered_at)
  values (gen_random_uuid(), a, v_missed, gen_random_uuid(), 'x', 'x', true, true, true, now() + interval '1 second');
  for i in 1..5 loop
    if exists (select 1 from public.get_practice_round('verb_dative', 'B1') where id = v_missed) then
      raise exception 'Practice test failed: a question answered right just now came back';
    end if;
  end loop;

  -- The overview: entries are counted once, old mistakes and retries are not counted.
  select * into o from public.get_practice_overview() where topic = 'case_dative';
  if o.journal_entries <> 2 then raise exception 'Practice test failed: case_dative has % entries', o.journal_entries; end if;
  select * into o from public.get_practice_overview() where topic = 'case_genitive';
  if o.journal_entries <> 0 then raise exception 'Practice test failed: an old mistake was counted'; end if;
  select * into o from public.get_practice_overview() where topic = 'verb_dative';
  if (o.answered, o.correct) <> (1, 0) then
    raise exception 'Practice test failed: score is % of %', o.correct, o.answered;
  end if;
  if (select count(*) from public.get_practice_overview()) <> 7 then
    raise exception 'Practice test failed: the overview does not have 7 topics';
  end if;

  -- A reported question disappears, also from the score.
  v_reported := v_missed;
  insert into public.practice_question_reports (user_id, question_id, reason) values (a, v_reported, 'wrong_answer');
  if (select answered from public.get_practice_overview() where topic = 'verb_dative') <> 0 then
    raise exception 'Practice test failed: a reported question still counts';
  end if;
  begin
    insert into public.practice_question_reports (user_id, question_id, reason) values (a, v_ids[2], 'other');
    raise exception 'Practice test failed: "other" without a comment was accepted';
  exception when check_violation then null;
  end;
  begin
    insert into public.practice_question_reports (user_id, question_id, reason, status) values (a, v_ids[2], 'unnatural', 'fixed');
    raise exception 'Practice test failed: a user set the report status';
  exception when insufficient_privilege then null;
  end;

  -- Writing for someone else.
  begin
    insert into public.practice_answers
      (id, user_id, question_id, round_id, chosen_preposition, chosen_determiner, preposition_correct, determiner_correct)
    values (gen_random_uuid(), b, v_missed, gen_random_uuid(), 'x', 'x', true, true);
    raise exception 'Practice test failed: user A answered for user B';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.practice_question_reports (user_id, question_id, reason) values (b, v_ids[3], 'unnatural');
    raise exception 'Practice test failed: user A reported for user B';
  exception when insufficient_privilege then null;
  end;

  -- The bank and the server tables cannot be changed or read by the app.
  begin
    update public.practice_questions set status = 'retired' where id = v_missed;
    raise exception 'Practice test failed: a user changed a question';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from public.practice_generation_runs;
    raise exception 'Practice test failed: a user can read generation runs';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from public.practice_open_reports;
    raise exception 'Practice test failed: a user can read the report view';
  exception when insufficient_privilege then null;
  end;

  update public.profiles set practice_level = 'B1' where user_id = a;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'Practice test failed: user A cannot set the level'; end if;
end $$;

-- User B sees nothing of A.
set local request.jwt.claims = '{"sub":"0000000b-0000-4000-8000-00000000000b","role":"authenticated"}';
do $$
begin
  if exists (select 1 from public.practice_answers) or exists (select 1 from public.practice_question_reports) then
    raise exception 'Practice test failed: user B can read user A''s answers or reports';
  end if;
  if exists (select 1 from public.get_practice_overview() where journal_entries > 0 or answered > 0) then
    raise exception 'Practice test failed: user B''s overview shows user A''s data';
  end if;
end $$;

set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
do $$
begin
  begin
    perform 1 from public.practice_questions;
    raise exception 'Practice test failed: anon can read questions';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.get_practice_overview();
    raise exception 'Practice test failed: anon can call get_practice_overview';
  exception when insufficient_privilege then null;
  end;
end $$;

-- As the owner: age the answers by two days, mark the report fixed, and shrink the bank to 12.
reset role;
do $$
begin
  if (select count(*) from public.practice_open_reports) <> 1 then
    raise exception 'Practice test failed: the report view does not show the report';
  end if;
end $$;
update public.practice_answers set answered_at = answered_at - interval '2 days';
update public.practice_question_reports set status = 'fixed';
update public.practice_questions q set status = 'retired'
 where topic = 'verb_dative'
   and q.id not in (select question_id from public.practice_answers)
   and q.id not in (select id from public.practice_questions
                     where topic = 'verb_dative' and level = 'A2' order by id limit 5);

set local role authenticated;
set local request.jwt.claims = '{"sub":"0000000a-0000-4000-8000-00000000000a","role":"authenticated"}';
do $$
declare
  o record;
begin
  -- One question is left at B1 (in review: right once, 24 hours ago) and five at A2.
  select count(*) as total, count(*) filter (where level = 'B1') as b1
    into o from public.get_practice_round('verb_dative', 'B1');
  if (o.total, o.b1) <> (6, 1) then
    raise exception 'Practice test failed: small bank gave % questions, % at B1', o.total, o.b1;
  end if;
  -- Migrations 0012 and 0013 explain every case question; verb and noun phrases are in the syllabus.
  if exists (select 1 from public.practice_questions
              where source = 'curated' and (verb_phrase is null) <> (phrase is not null)) then
    raise exception 'Practice test failed: a question has no meaning';
  end if;
  if exists (select 1 from public.practice_questions
              where source = 'curated' and (sentence_en is null or sentence_vi is null)) then
    raise exception 'Practice test failed: a sentence has no translation';
  end if;
  raise notice 'All practice tests passed.';
end $$;

rollback;
