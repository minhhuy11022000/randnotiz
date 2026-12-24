-- Randnotiz: the Practice tab (docs/plans/2-practice-tab-spec.md, section 7).
-- Migrations are append-only. Never edit this file after it has run on a shared environment.
--
-- * practice_questions: one question bank for all users. Retired, never deleted.
-- * practice_answers: every answered question, so missed ones come back.
-- * practice_question_reports: faulty questions reported by users.
-- * practice_open_reports: the open reports with their question, for Supabase Studio.
-- * practice_generation_runs: AI batches that add questions. Server only.
-- * profiles.practice_level: the level picked in the app.
-- * get_practice_round(), get_practice_overview(): what the app asks for.

create table public.practice_questions (
  id uuid primary key default gen_random_uuid(),
  topic text not null check (topic in
    ('case_dative', 'case_accusative', 'case_two_way', 'case_genitive', 'verb_accusative', 'verb_dative')),
  level text not null check (level in ('A1', 'A2', 'B1', 'B2')),
  -- Contains "{prep} {det} " once.
  sentence text not null check (sentence like '%{prep} {det} %'),
  preposition text not null,
  -- Four, including the answer.
  preposition_options text[] not null
    check (cardinality(preposition_options) = 4 and preposition = any (preposition_options)),
  determiner text not null,
  -- Three, including the answer.
  determiner_options text[] not null
    check (cardinality(determiner_options) = 3 and determiner = any (determiner_options)),
  -- Dictionary form of the article: der, ein, mein ...
  article text not null,
  -- Nominative with definite article: "der Bus", "die Kinder".
  noun_base text not null,
  -- Plays no part when plural is true.
  gender text not null check (gender in ('m', 'f', 'n')),
  plural boolean not null default false,
  grammatical_case text not null check (grammatical_case in ('accusative', 'dative', 'genitive')),
  two_way_use text check (two_way_use in ('direction', 'place', 'time')),
  verb_phrase text,
  source text not null check (source in ('curated', 'ai')),
  status text not null default 'active' check (status in ('active', 'retired')),
  -- The finished sentence in lower case. Stops duplicates.
  sentence_key text generated always as
    (lower(replace(replace(sentence, '{prep}', preposition), '{det}', determiner))) stored unique,
  generation_run_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index practice_questions_pick on public.practice_questions (topic, level) where status = 'active';

create table public.practice_answers (
  id uuid primary key,  -- made on the device, so a resend is harmless
  user_id uuid not null references auth.users(id) on delete cascade,
  question_id uuid not null references public.practice_questions(id),
  round_id uuid not null,
  chosen_preposition text not null,
  chosen_determiner text not null,
  preposition_correct boolean not null,
  determiner_correct boolean not null,
  is_retry boolean not null default false,
  answered_at timestamptz not null default now()
);
create index practice_answers_by_user on public.practice_answers (user_id, question_id, answered_at desc);

create table public.practice_question_reports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  question_id uuid not null references public.practice_questions(id),
  reason text not null check (reason in ('wrong_answer', 'several_answers', 'unnatural', 'other')),
  comment text check (char_length(comment) <= 500),
  status text not null default 'open' check (status in ('open', 'fixed', 'retired', 'dismissed')),
  created_at timestamptz not null default now(),
  check (reason <> 'other' or char_length(trim(coalesce(comment, ''))) > 0)
);
create unique index practice_reports_one_open
  on public.practice_question_reports (user_id, question_id) where status = 'open';

create table public.practice_generation_runs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  topic text not null,
  level text not null,
  status text not null default 'running' check (status in ('running', 'done', 'failed')),
  accepted int not null default 0,
  -- Counts by reason, for example {"several_prepositions_fit": 2}. No sentences.
  rejected jsonb not null default '{}',
  created_at timestamptz not null default now(),
  finished_at timestamptz
);
create unique index practice_runs_one_running
  on public.practice_generation_runs (topic, level) where status = 'running';

alter table public.practice_questions
  add foreign key (generation_run_id) references public.practice_generation_runs(id);
alter table public.profiles
  add column practice_level text check (practice_level in ('A1', 'A2', 'B1', 'B2'));

alter table public.practice_questions enable row level security;
alter table public.practice_answers enable row level security;
alter table public.practice_question_reports enable row level security;
alter table public.practice_generation_runs enable row level security;  -- no policies: server only

create policy "signed-in users read questions" on public.practice_questions
  for select to authenticated using (status = 'active');
create policy "owner reads answers" on public.practice_answers
  for select to authenticated using (auth.uid() = user_id);
create policy "owner adds answers" on public.practice_answers
  for insert to authenticated with check (auth.uid() = user_id);
create policy "owner reads reports" on public.practice_question_reports
  for select to authenticated using (auth.uid() = user_id);
create policy "owner adds reports" on public.practice_question_reports
  for insert to authenticated with check (auth.uid() = user_id and status = 'open');

-- Explicit, so this does not depend on the project's default privileges.
revoke all on public.practice_questions, public.practice_answers,
  public.practice_question_reports, public.practice_generation_runs from anon, authenticated;
grant select on public.practice_questions to authenticated;
grant select, insert on public.practice_answers, public.practice_question_reports to authenticated;
grant all on public.practice_questions, public.practice_answers,
  public.practice_question_reports, public.practice_generation_runs to service_role;

create view public.practice_open_reports with (security_invoker = true) as
  select r.created_at, r.reason, r.comment, q.topic, q.level, q.source,
         q.sentence, q.preposition, q.preposition_options, q.determiner, q.determiner_options,
         r.id as report_id, q.id as question_id
    from public.practice_question_reports r
    join public.practice_questions q on q.id = r.question_id
   where r.status = 'open'
   order by r.created_at;
revoke all on public.practice_open_reports from anon, authenticated;

-- ---------------------------------------------------------------------------
-- get_practice_overview()
-- ---------------------------------------------------------------------------

-- One row per topic: the journal mistakes of the last 30 days (spec section 4.1) and the
-- last 20 answers (section 4.3). The rules match backend/practice/syllabus-v1.json; a Deno
-- test checks that.
create function public.get_practice_overview()
returns table (topic text, journal_entries int, last_journal_at timestamptz, answered int, correct int)
language sql
stable
security invoker
set search_path = ''
as $$
  with rules (topic, rule_id) as (
    values
      ('case_dative', 'kasus.dativ.mit'),
      ('case_dative', 'kasus.dativ.praeposition'),
      ('case_accusative', 'kasus.akkusativ.praeposition'),
      ('case_two_way', 'kasus.wechselpraeposition'),
      ('case_genitive', 'kasus.genitiv'),
      ('verb_accusative', 'verbprep.praeposition'),
      ('verb_accusative', 'verbprep.kasus'),
      ('verb_dative', 'verbprep.praeposition'),
      ('verb_dative', 'verbprep.kasus')
  ), topics (topic) as (
    select distinct r.topic from rules r
  ), journal as (
    select r.topic, count(distinct e.entry_id)::int as entries, max(e.created_at) as last_at
      from public.error_events e
      join rules r on r.rule_id = e.rule_id
     where e.created_at >= now() - interval '30 days'
       and not e.possible_stt_artifact
     group by r.topic
  ), answers as (
    select q.topic,
           a.preposition_correct and a.determiner_correct as correct,
           row_number() over (partition by q.topic order by a.answered_at desc, a.id) as n
      from public.practice_answers a
      join public.practice_questions q on q.id = a.question_id
     where not a.is_retry
       and not exists (
         select 1 from public.practice_question_reports rep
          where rep.question_id = a.question_id and rep.status <> 'fixed'
       )
  ), scores as (
    select a.topic, count(*)::int as answered, (count(*) filter (where a.correct))::int as correct
      from answers a
     where a.n <= 20
     group by a.topic
  )
  select t.topic, coalesce(j.entries, 0), j.last_at, coalesce(s.answered, 0), coalesce(s.correct, 0)
    from topics t
    left join journal j on j.topic = t.topic
    left join scores s on s.topic = t.topic;
$$;

-- ---------------------------------------------------------------------------
-- get_practice_round()
-- ---------------------------------------------------------------------------

-- Up to 10 questions for the signed-in user (spec section 4.2). p_topic is a topic id or
-- 'mixed'. Runs with the caller's rights, so row level security limits answers, reports
-- and error events to the user's own, and hides retired questions.
create function public.get_practice_round(p_topic text, p_level text)
returns setof public.practice_questions
language sql
volatile
security invoker
set search_path = ''
as $$
  with latest as (
    select a.question_id,
           a.preposition_correct and a.determiner_correct as correct,
           a.answered_at,
           row_number() over (partition by a.question_id order by a.answered_at desc, a.id) as n
      from public.practice_answers a
  ), history as (
    select l.question_id,
           bool_and(l.correct) filter (where l.n = 1) as last_correct,
           bool_and(l.correct) filter (where l.n = 2) as previous_correct,
           max(l.answered_at) as last_at
      from latest l
     where l.n <= 2
     group by l.question_id
  ), levels as (
    select array['A1', 'A2', 'B1', 'B2'] as list
  ), open_questions as (
    -- Active questions up to the level that the user has not reported.
    select q.id, q.topic, q.level, h.last_at,
           h.last_correct is not null and (
             not h.last_correct
             or (h.previous_correct is false and h.last_at < now() - interval '24 hours')
           ) as in_review
      from levels v, public.practice_questions q
      left join history h on h.question_id = q.id
     where q.status = 'active'
       and (p_topic = 'mixed' or q.topic = p_topic)
       and array_position(v.list, q.level) <= array_position(v.list, p_level)
       and not exists (
         select 1 from public.practice_question_reports rep
          where rep.question_id = q.id and rep.status <> 'fixed'
       )
  ), pool as materialized (
    select o.id, o.topic, o.in_review, o.last_at, random() as r,
           -- 1 new and 2 seen at this level, 3 new and 4 seen below it.
           case when o.level = p_level then 1 else 3 end
             + case when o.last_at is null then 0 else 1 end as tier
      from open_questions o
     where o.in_review or o.last_at is null or o.last_at < now() - interval '24 hours'
  ), review as (
    -- 1. Review, at most 4.
    select p.id from pool p where p.in_review order by p.r limit 4
  ), ranked as (
    -- New before seen, this level before lower ones, within each topic.
    select p.*, row_number() over (partition by p.topic, p.in_review order by p.tier, p.last_at, p.r) as n
      from pool p
     where p.id not in (select id from review)
  ), focus_topics as (
    -- 2. Mixed only: half of what is left goes to the two topics with the most journal mistakes.
    select o.topic
      from public.get_practice_overview() o
     where p_topic = 'mixed'
       and o.journal_entries > 0
       and o.topic in (select p.topic from pool p)
     order by o.journal_entries desc, o.last_journal_at desc, o.topic
     limit 2
  ), focus as (
    select k.id
      from ranked k
     where not k.in_review and k.topic in (select f.topic from focus_topics f)
     order by k.n, k.r
     limit (10 - (select count(*) from review)) / 2
  ), rest as (
    -- 3. The rest. For Mixed, one question from each topic in turn. Leftover review
    --    questions come last.
    select k.id
      from ranked k
     where k.id not in (select id from focus)
     order by k.in_review, k.n, k.r
     limit 10 - (select count(*) from review) - (select count(*) from focus)
  )
  select q.*
    from public.practice_questions q
   where q.id in (select id from review union all select id from focus union all select id from rest)
   order by random();
$$;

revoke execute on function public.get_practice_round(text, text) from public, anon;
revoke execute on function public.get_practice_overview() from public, anon;
grant execute on function public.get_practice_round(text, text) to authenticated;
grant execute on function public.get_practice_overview() to authenticated;
