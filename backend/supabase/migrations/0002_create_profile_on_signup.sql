-- Randnotiz: create a profile row automatically for every new auth user.
-- Migrations are append-only. Never edit this file after it has run on a shared environment.
--
-- Supabase stores signed-in users in auth.users. public.profiles is our own table,
-- so nothing fills it unless we do. This trigger inserts a minimal row on sign-up.
-- Every other column has a default or is nullable, so the insert cannot fail on
-- missing values. Onboarding and Settings fill in the rest later.

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (user_id)
  values (new.id)
  on conflict (user_id) do nothing;
  return new;
end;
$$;

-- Only the trigger should call this function, never a client.
revoke execute on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Backfill: users who signed in before this migration have no profile yet.
insert into public.profiles (user_id)
select id from auth.users
on conflict (user_id) do nothing;
