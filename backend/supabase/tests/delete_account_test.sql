-- Randnotiz: tests for delete_account() (migration 0014).
--
-- Run like rls_test.sql. It passes when the script finishes without an error, and fails with
-- an error that starts with "Delete test failed:". Everything is rolled back.

begin;

insert into auth.users (id, email) values
  ('0000000a-0000-4000-8000-0000000000da', 'delete-test-a@example.com'),
  ('0000000b-0000-4000-8000-0000000000db', 'delete-test-b@example.com');

-- One row in every table that points to a user. The profile comes from the sign-up trigger.
create function pg_temp.fill(p_user uuid) returns void language plpgsql as $$
declare
  v_entry uuid;
  v_question uuid := (select id from public.practice_questions limit 1);
begin
  insert into public.entries (user_id, original_text, input_method, entry_date)
  values (p_user, 'Hallo.', 'typed', current_date) returning id into v_entry;
  insert into public.error_events (user_id, entry_id, category, rule_id, entry_error_count, entry_word_count, input_method, prompt_version)
  values (p_user, v_entry, 'Kasus', 'kasus.sonstiges', 1, 1, 'typed', 'v3');
  insert into public.correction_turns (user_id, day, entry_id) values (p_user, current_date, v_entry);
  insert into public.practice_answers (id, user_id, question_id, round_id, chosen_preposition, chosen_determiner, preposition_correct, determiner_correct)
  values (gen_random_uuid(), p_user, v_question, gen_random_uuid(), 'auf', 'den', true, true);
  insert into public.practice_question_reports (user_id, question_id, reason) values (p_user, v_question, 'unnatural');
  insert into public.ai_call_logs (user_id, entry_id, function_name, provider, model, attempt, latency_ms, validation_result)
  values (p_user, v_entry, 'delete-test', 'test', 'test', 1, 1, 'valid');
end $$;
select pg_temp.fill(id) from auth.users where email like 'delete-test-_@example.com';

-- Rows that still name the user, in any public table with a user_id column.
create function pg_temp.rows_of(p_user uuid) returns int language plpgsql as $$
declare
  v_table regclass;
  v_count int;
  v_total int := 0;
begin
  for v_table in
    select a.attrelid::regclass
      from pg_attribute a join pg_class c on c.oid = a.attrelid
     where c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
       and a.attname = 'user_id' and not a.attisdropped
  loop
    execute format('select count(*) from %s where user_id = $1', v_table) into v_count using p_user;
    v_total := v_total + v_count;
  end loop;
  return v_total;
end $$;

do $$
begin
  if pg_temp.rows_of('0000000a-0000-4000-8000-0000000000da') <> 7
     or pg_temp.rows_of('0000000b-0000-4000-8000-0000000000db') <> 7 then
    raise exception 'Delete test failed: expected 7 rows per user before deleting';
  end if;
end $$;

-- Without an account there is nothing to call.
set local role anon;
do $$
begin
  begin
    perform public.delete_account();
    raise exception 'Delete test failed: anon called delete_account';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- A token without a user id is refused.
set local role authenticated;
set local request.jwt.claims = '{"role":"authenticated"}';
do $$
begin
  begin
    perform public.delete_account();
    raise exception 'Delete test failed: accepted a token without a user';
  exception when insufficient_privilege then null;
  end;
end $$;

-- User A deletes their account, and a retry does no harm.
set local request.jwt.claims = '{"sub":"0000000a-0000-4000-8000-0000000000da","role":"authenticated"}';
select public.delete_account();
select public.delete_account();
reset role;

do $$
begin
  if exists (select 1 from auth.users where id = '0000000a-0000-4000-8000-0000000000da') then
    raise exception 'Delete test failed: the account is still there';
  end if;
  if pg_temp.rows_of('0000000a-0000-4000-8000-0000000000da') <> 0 then
    raise exception 'Delete test failed: rows of the deleted user are left';
  end if;
  if (select count(*) from public.ai_call_logs where function_name = 'delete-test' and user_id is null and entry_id is null) <> 1 then
    raise exception 'Delete test failed: the call log was not kept without the user';
  end if;
  if not exists (select 1 from auth.users where id = '0000000b-0000-4000-8000-0000000000db')
     or pg_temp.rows_of('0000000b-0000-4000-8000-0000000000db') <> 7 then
    raise exception 'Delete test failed: another user lost data';
  end if;
  raise notice 'All delete tests passed.';
end $$;

rollback;
