-- Randnotiz: tests for the words synced from Anki (migration 0018).
--
-- Run like rls_test.sql. It passes when the script finishes without an error, and fails with
-- an error that starts with "Anki sync test failed:". Everything is rolled back.

begin;

insert into auth.users (id, email) values
  ('0000000a-0000-4000-8000-00000000000a', 'anki-test-a@example.com'),
  ('0000000b-0000-4000-8000-00000000000b', 'anki-test-b@example.com');

create function pg_temp.sign_in(p_user text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::text, true),
         set_config('request.jwt.claim.sub', p_user, true);
$$;

set local role authenticated;
select pg_temp.sign_in('0000000a-0000-4000-8000-00000000000a');
do $$
declare
  a constant uuid := '0000000a-0000-4000-8000-00000000000a';
  b constant uuid := '0000000b-0000-4000-8000-00000000000b';
  first_sync timestamptz;
  bad jsonb;
begin
  insert into public.anki_syncs (user_id, library, synced_at)
  values (a, '{"noteTypes":[],"notes":[{"id":"1"}]}', '2001-01-01')
  returning synced_at into first_sync;
  if first_sync < now() then raise exception 'Anki sync test failed: the page can set synced_at'; end if;

  -- What the page sends on every later sync.
  insert into public.anki_syncs (user_id, library) values (a, '{"noteTypes":[],"notes":[{"id":"1"},{"id":"2"}]}')
  on conflict (user_id) do update set user_id = excluded.user_id, library = excluded.library;
  if not exists (select 1 from public.anki_syncs where note_count = 2 and synced_at > first_sync) then
    raise exception 'Anki sync test failed: a second sync must replace the words and the time';
  end if;

  begin
    insert into public.anki_syncs (user_id, library) values (b, '{"noteTypes":[],"notes":[]}');
    raise exception 'Anki sync test failed: a user can write for someone else';
  exception when insufficient_privilege then null;
  end;

  foreach bad in array array['{}', '[]', '{"notes":[]}', '{"notes":{},"noteTypes":[]}']::jsonb[] loop
    begin
      update public.anki_syncs set library = bad;
      raise exception 'Anki sync test failed: accepted %', bad;
    exception when check_violation or invalid_parameter_value then null;
    end;
  end loop;
end $$;

select pg_temp.sign_in('0000000b-0000-4000-8000-00000000000b');
do $$
declare
  touched int;
begin
  if exists (select 1 from public.anki_syncs) then
    raise exception 'Anki sync test failed: a user can read the words of someone else';
  end if;
  delete from public.anki_syncs;
  get diagnostics touched = row_count;
  if touched <> 0 then raise exception 'Anki sync test failed: a user can delete the words of someone else'; end if;
end $$;

reset role;
set local role anon;
do $$
begin
  perform 1 from public.anki_syncs;
  raise exception 'Anki sync test failed: signed-out visitors can read';
exception when insufficient_privilege then null;
end $$;

reset role;
delete from auth.users where id = '0000000a-0000-4000-8000-00000000000a';
do $$
begin
  if exists (select 1 from public.anki_syncs) then
    raise exception 'Anki sync test failed: words stay after the account is deleted';
  end if;
end $$;

rollback;
