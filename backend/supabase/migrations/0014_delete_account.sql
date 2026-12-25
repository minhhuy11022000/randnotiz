-- Randnotiz: lets signed-in users delete their own account from Settings.
-- Migrations are append-only. Never edit this file after it has run on a shared environment.
--
-- Deleting the auth.users row removes everything that belongs to the person through the
-- "on delete cascade" foreign keys: entries, error events, profile, practice answers,
-- question reports, correction turns, and Supabase's own sessions and identities.
-- ai_call_logs and practice_generation_runs keep their rows without the user id
-- ("on delete set null"). They hold only technical numbers, never entry text.
--
-- A new table with user data must reference auth.users(id) on delete cascade.

-- Takes no argument: the account always comes from the caller's access token, so nobody
-- can delete someone else's. Runs as its owner, because users have no rights on auth.users.
create function public.delete_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id constant uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'not signed in' using errcode = 'insufficient_privilege';
  end if;
  -- No error when the row is already gone, so a retry after a lost response succeeds.
  delete from auth.users where id = v_user_id;
end;
$$;

revoke execute on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
