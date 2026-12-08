-- Randnotiz: initial schema (development plan section 4.1).
-- Migrations are append-only. Never edit this file after it has run on a shared environment.

create table public.entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  original_text text not null,
  corrected_text text,
  input_method text not null check (input_method in ('typed', 'voice')),
  stt_engine text,
  stt_version text,
  entry_date date not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  -- One entry per day. Remove if multiple entries per day are allowed later.
  unique (user_id, entry_date)
);

create table public.error_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  entry_id uuid not null references public.entries(id) on delete cascade,
  category text not null,
  rule_id text not null,
  entry_error_count int not null,
  entry_word_count int not null,
  input_method text not null,
  possible_stt_artifact boolean not null default false,
  transcript_edit_ratio real,
  prompt_version text not null,
  created_at timestamptz not null default now()
);

create table public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  timezone text not null default 'UTC',
  reminder_time time,
  -- Privacy notice gate (plan section 4.4).
  privacy_accepted_at timestamptz,
  created_at timestamptz not null default now()
);

alter table public.entries enable row level security;
alter table public.error_events enable row level security;
alter table public.profiles enable row level security;

create policy "owner reads entries" on public.entries
  for select using (auth.uid() = user_id);
create policy "owner writes entries" on public.entries
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Corrections are written by the Edge Function with the service role, so there is
-- no client update or delete policy. This keeps the correction record tamper-resistant.
create policy "owner reads error events" on public.error_events
  for select using (auth.uid() = user_id);
create policy "owner writes error events" on public.error_events
  for insert with check (auth.uid() = user_id);

create policy "owner manages profile" on public.profiles
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
