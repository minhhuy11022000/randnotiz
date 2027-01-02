-- Randnotiz: words synced from Anki on the computer (web/), for "Write sentences".
-- Migrations are append-only. Never edit this file after it has run on a shared environment.
--
-- One row per person, replaced as a whole with every sync. The web page writes it, and the
-- app downloads it when synced_at has changed. It holds only the decks chosen on the page.

create table public.anki_syncs (
  user_id uuid primary key references auth.users(id) on delete cascade,
  -- The same JSON as SentenceLibrary in the app:
  -- {"noteTypes":[{"id","name","fields"}],"notes":[{"id","noteType","deck","fields"}]}
  library jsonb not null,
  note_count int generated always as (jsonb_array_length(library -> 'notes')) stored,
  -- Set by the trigger, never by the page.
  synced_at timestamptz not null default now(),
  constraint anki_syncs_library_shape check (
    coalesce(jsonb_typeof(library -> 'notes') = 'array' and jsonb_typeof(library -> 'noteTypes') = 'array', false)
  ),
  -- The page stops at 8 MB (MAX_LIBRARY_BYTES in web/src/sync.ts). jsonb prints with more spaces.
  constraint anki_syncs_library_size check (octet_length(library::text) <= 12 * 1024 * 1024)
);

create function public.set_anki_synced_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.synced_at := clock_timestamp();
  return new;
end;
$$;

create trigger set_anki_synced_at
  before insert or update on public.anki_syncs
  for each row execute function public.set_anki_synced_at();

alter table public.anki_syncs enable row level security;

create policy "owner manages anki sync" on public.anki_syncs
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

revoke all on public.anki_syncs from anon, authenticated;
grant select, insert, update, delete on public.anki_syncs to authenticated;
grant all on public.anki_syncs to service_role;
