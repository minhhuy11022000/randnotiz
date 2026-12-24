-- Randnotiz: a seventh Practice topic, nouns with a fixed preposition ("Mitleid mit").
-- Spec: docs/plans/2-practice-tab-spec.md, section 3.8. The questions come in 0010.
-- Migrations are append-only. Never edit this file after it has run on a shared environment.

alter table public.practice_questions drop constraint practice_questions_topic_check;
alter table public.practice_questions add constraint practice_questions_topic_check check (topic in
  ('case_dative', 'case_accusative', 'case_two_way', 'case_genitive', 'verb_accusative', 'verb_dative',
   'noun_preposition'));

comment on column public.practice_questions.verb_phrase is
  'The verb or noun with its preposition: "warten auf", "Mitleid mit". Null in case topics.';

-- One row per topic: the journal mistakes of the last 30 days (spec section 4.1) and the
-- last 20 answers (section 4.3). The rules match backend/practice/syllabus-v1.json; a Deno
-- test checks that. "noun_preposition" has no journal rule, so its journal count stays 0.
create or replace function public.get_practice_overview()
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
    values
      ('case_dative'),
      ('case_accusative'),
      ('case_two_way'),
      ('case_genitive'),
      ('verb_accusative'),
      ('verb_dative'),
      ('noun_preposition')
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
