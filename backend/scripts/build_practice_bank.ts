// Turns the question banks in backend/practice into seed migrations, after checking every
// question the way AI questions are checked (spec section 5.3, "By code").
//
//   deno run --allow-read --allow-write backend/scripts/build_practice_bank.ts
//
// Migrations are append-only. Once a bank has run on a shared environment, new questions
// need a new bank file with its own migration. Only the newest one is written; a Deno test
// checks that the older ones still match.

import {
  articleForm,
  ARTICLES,
  type Case,
  checkDraft,
  type Gender,
  type Level,
  type QuestionRow,
  type Syllabus,
  type TwoWayUse,
} from "../supabase/functions/_shared/practice.ts";

const BACKEND = new URL("../", import.meta.url);

export type Bank = { file: string; migration: string; title: string };
/** Oldest first. */
export const BANKS: Bank[] = [
  {
    file: "questions-v1.txt",
    migration: "0007_practice_question_bank_v1.sql",
    title: "the starting question bank for the Practice tab",
  },
  {
    file: "questions-v2.txt",
    migration: "0008_practice_question_bank_v2.sql",
    title: "more verbs with prepositions for the Practice tab",
  },
  {
    file: "questions-v3.txt",
    migration: "0010_practice_question_bank_v3.sql",
    title: "nouns with prepositions for the Practice tab",
  },
];

export function migrationURL(bank: Bank): URL {
  return new URL(`supabase/migrations/${bank.migration}`, BACKEND);
}

export async function loadSyllabus(): Promise<Syllabus> {
  return JSON.parse(await Deno.readTextFile(new URL("practice/syllabus-v1.json", BACKEND)));
}

export async function loadBank(bank: Bank, syllabus: Syllabus): Promise<QuestionRow[]> {
  return parseBank(await Deno.readTextFile(new URL(`practice/${bank.file}`, BACKEND)), syllabus, bank.file);
}

/** Throws with the line number on the first question that fails a check. */
export function parseBank(text: string, syllabus: Syllabus, file = "questions"): QuestionRow[] {
  const rows: QuestionRow[] = [];
  let group: { topic: string; level: Level } | null = null;
  for (const [index, raw] of text.split("\n").entries()) {
    const line = raw.trim();
    const fail = (reason: string): never => {
      throw new Error(`${file}:${index + 1}: ${reason}: ${line}`);
    };
    if (line.startsWith("## ")) {
      const [topic, level] = line.slice(3).split(" ");
      group = { topic, level: level as Level };
      continue;
    }
    if (line === "" || line.startsWith("#")) continue;
    if (!group) return fail("question before the first group");

    const [marked, wrong, nounField, extra = ""] = line.split("|").map((part) => part.trim());
    const match = marked.match(/^(.*)\[(\S+) (\S+) (\S+)\](.*)$/);
    if (!match) return fail("no [preposition article noun]");
    const [, before, preposition, written, noun, after] = match;
    const plural = nounField.endsWith(" pl");
    const nounBase = nounField.replace(/ pl$/, "");
    const topic = syllabus.topics.find((t) => t.id === group!.topic) ?? fail("unknown topic");
    const phrase = topic.kind === "case" ? null : `${extra} ${preposition}`;
    const use = topic.kind === "case" && topic.case === null ? extra as TwoWayUse : null;
    const answerCase: Case = topic.kind === "noun"
      ? (syllabus.nouns.find((n) => n.phrase === phrase) ?? fail("noun_not_in_syllabus")).case
      : topic.case ?? (use === "direction" ? "accusative" : "dative");
    // The gender of a plural noun plays no part in its forms, so "die Kinder" needs none.
    const gender = (plural ? "n" : { der: "m", die: "f", das: "n" }[nounBase.split(" ")[0]]) as Gender;
    // The case comes from the topic, so a wrongly written article matches no form here.
    const article = ARTICLES.find((a) => articleForm(a, gender, plural, answerCase) === written) ??
      fail("wrong article");

    const result = checkDraft(
      {
        sentence: `${before}{prep} {det} ${noun}${after}`,
        preposition,
        wrong_prepositions: wrong.split(" "),
        article,
        noun,
        noun_base: nounBase,
        gender,
        plural,
        case: answerCase,
        use,
        verb_phrase: phrase,
      },
      group.topic,
      group.level,
      syllabus,
    );
    if (!result.ok) return fail(result.reason);
    rows.push(result.row);
  }
  return rows;
}

export function migrationSQL(bank: Bank, rows: QuestionRow[]): string {
  const text = (value: string | null) => value === null ? "null" : `'${value.replaceAll("'", "''")}'`;
  const list = (values: string[]) => text(`{${values.join(",")}}`);
  const values = rows.map((r) =>
    `  (${
      [
        text(r.topic),
        text(r.level),
        text(r.sentence),
        text(r.preposition),
        list(r.preposition_options),
        text(r.determiner),
        list(r.determiner_options),
        text(r.article),
        text(r.noun_base),
        text(r.gender),
        String(r.plural),
        text(r.grammatical_case),
        text(r.two_way_use),
        text(r.verb_phrase),
        "'curated'",
      ].join(", ")
    })`
  );
  return `-- Randnotiz: ${bank.title} (${rows.length} questions).
-- Migrations are append-only. Never edit this file after it has run on a shared environment.
--
-- Generated by backend/scripts/build_practice_bank.ts from backend/practice/${bank.file}.
-- A Deno test checks that both match.

insert into public.practice_questions
  (topic, level, sentence, preposition, preposition_options, determiner, determiner_options,
   article, noun_base, gender, plural, grammatical_case, two_way_use, verb_phrase, source)
values
${values.join(",\n")};
`;
}

if (import.meta.main) {
  const bank = BANKS[BANKS.length - 1];
  const rows = await loadBank(bank, await loadSyllabus());
  await Deno.writeTextFile(migrationURL(bank), migrationSQL(bank, rows));
  console.log(`${rows.length} questions written to ${migrationURL(bank).pathname}`);
}
