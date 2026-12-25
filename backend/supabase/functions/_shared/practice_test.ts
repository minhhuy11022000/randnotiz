// Run: cd backend/supabase/functions/correct-entry && deno test --allow-read . ../_shared
import { assert, assertEquals } from "@std/assert";
import {
  articleForm,
  articleOptions,
  ARTICLES,
  type Case,
  checkDraft,
  type Gender,
  type QuestionDraft,
} from "./practice.ts";
import {
  BANKS,
  loadBank,
  loadSyllabus,
  migrationSQL,
  migrationURL,
  parseBank,
} from "../../../scripts/build_practice_bank.ts";
import {
  loadMeanings,
  MEANINGS_MIGRATION,
  meaningsSQL,
  VIETNAMESE_MIGRATION,
  vietnameseSQL,
} from "../../../scripts/build_practice_meanings.ts";
import {
  loadTranslations,
  TRANSLATIONS_MIGRATION,
  translationsSQL,
} from "../../../scripts/build_practice_translations.ts";

const syllabus = await loadSyllabus();
const banks = await Promise.all(BANKS.map((bank) => loadBank(bank, syllabus)));

const BUS: QuestionDraft = {
  sentence: "Ich warte schon lange {prep} {det} Bus.",
  preposition: "auf",
  wrong_prepositions: ["für", "über", "um"],
  article: "der",
  noun: "Bus",
  noun_base: "der Bus",
  gender: "m",
  plural: false,
  case: "accusative",
  use: null,
  verb_phrase: "warten auf",
};

const check = (changes: Partial<QuestionDraft>, topic = "verb_accusative", level: "A1" | "A2" | "B1" | "B2" = "A2") => {
  const result = checkDraft({ ...BUS, ...changes }, topic, level, syllabus);
  return result.ok ? "ok" : result.reason;
};

Deno.test("article forms", () => {
  const forms = (article: string, gender: Gender, plural = false) =>
    (["nominative", "accusative", "dative", "genitive"] as const)
      .map((c) => articleForm(article, gender, plural, c)).join(" ");
  assertEquals(forms("der", "m"), "der den dem des");
  assertEquals(forms("der", "f"), "die die der der");
  assertEquals(forms("der", "n"), "das das dem des");
  assertEquals(forms("der", "n", true), "die die den der");
  assertEquals(forms("ein", "m"), "ein einen einem eines");
  assertEquals(forms("unser", "f"), "unsere unsere unserer unserer");
  assertEquals(forms("mein", "n"), "mein mein meinem meines");
  assertEquals(forms("ihr", "n", true), "ihre ihre ihren ihrer");
  assertEquals(articleForm("ein", "m", true, "dative"), null);
  assertEquals(articleForm("kein", "m", false, "dative"), null);
});

Deno.test("step 2 always offers three different forms, one of them right", () => {
  for (const article of ARTICLES) {
    for (const gender of ["m", "f", "n"] as const) {
      for (const plural of [false, true]) {
        for (const c of ["accusative", "dative", "genitive"] as Case[]) {
          const answer = articleForm(article, gender, plural, c);
          if (!answer) continue;
          const options = articleOptions(article, gender, plural, c);
          assertEquals(new Set(options).size, 3, `${article} ${gender} ${plural} ${c}`);
          assert(options.includes(answer));
          const dative = articleForm(article, gender, plural, "dative")!;
          if (c === "genitive" && dative !== answer) assert(!options.includes(dative));
        }
      }
    }
  }
  assertEquals(articleOptions("der", "m", false, "accusative"), ["dem", "den", "der"]);
  assertEquals(articleOptions("der", "f", false, "accusative"), ["den", "der", "die"]);
  assertEquals(articleOptions("der", "m", false, "genitive"), ["den", "der", "des"]);
});

Deno.test("a good draft becomes a row with its article and options", () => {
  const result = checkDraft(BUS, "verb_accusative", "A2", syllabus);
  assert(result.ok);
  assertEquals(result.row.determiner, "den");
  assertEquals(result.row.determiner_options, ["dem", "den", "der"]);
  assertEquals(result.row.preposition_options, ["auf", "für", "um", "über"]);
});

Deno.test("each check rejects its bad draft", () => {
  assertEquals(check({}), "ok");
  assertEquals(check({}, "verb_accusative", "A1"), "topic_not_open");
  assertEquals(check({}, "nonsense"), "topic_not_open");
  assertEquals(check({ sentence: "Ich warte {prep} den Bus." }), "bad_gaps");
  assertEquals(check({ sentence: "{prep} {det} Bus warte ich." }), "gap_starts_sentence");
  assertEquals(check({ sentence: "Es regnet. {prep} {det} Bus warte ich." }), "gap_starts_sentence");
  assertEquals(check({ sentence: "Ich warte {prep} {det} neuen Bus." }), "noun_not_after_gaps");
  assertEquals(check({ sentence: "Ich warte {prep} {det} Busfahrer." }), "noun_not_after_gaps");
  assertEquals(check({ sentence: "Ich warte {prep} {det} Bus am Markt" }), "bad_sentence_end");
  assertEquals(check({ sentence: "Ich warte " + "sehr ".repeat(15) + "{prep} {det} Bus." }), "too_long");
  assertEquals(check({ verb_phrase: "verzichten auf" }), "verb_not_in_syllabus");
  assertEquals(check({ preposition: "an", wrong_prepositions: ["für", "über", "um"] }), "wrong_preposition_for_verb");
  assertEquals(check({ case: "dative" }), "wrong_case");
  assertEquals(check({ noun_base: "das Bus" }), "bad_noun_base");
  assertEquals(check({ wrong_prepositions: ["für", "für", "um"] }), "bad_preposition_options");
  assertEquals(check({ wrong_prepositions: ["für", "auf", "um"] }), "bad_preposition_options");
  assertEquals(check({ wrong_prepositions: ["für", "bis", "um"] }), "unknown_preposition");
  assertEquals(check({ article: "kein" }), "bad_article");
  assertEquals(
    check({ sentence: "Ich freue mich {prep} {det} Bus.", verb_phrase: "sich freuen auf" }),
    "option_also_fits_verb",
  );
});

Deno.test("nouns: the noun decides the preposition and the case", () => {
  const dog: Partial<QuestionDraft> = {
    sentence: "Ich habe Mitleid {prep} {det} Hund.",
    preposition: "mit",
    wrong_prepositions: ["an", "über", "zu"],
    noun: "Hund",
    noun_base: "der Hund",
    case: "dative",
    verb_phrase: "Mitleid mit",
  };
  const noun = (changes: Partial<QuestionDraft>, level: "A2" | "B1" = "B1") =>
    check({ ...dog, ...changes }, "noun_preposition", level);
  assertEquals(noun({}), "ok");
  assertEquals(noun({}, "A2"), "topic_not_open");
  assertEquals(noun({ case: "accusative" }), "wrong_case");
  assertEquals(noun({ verb_phrase: "Bedarf an" }), "noun_not_in_syllabus");
  assertEquals(noun({ verb_phrase: "Angst vor" }), "wrong_preposition_for_noun");
  assertEquals(noun({ use: "place" }), "unexpected_use");
  assertEquals(
    noun({
      sentence: "Die Entscheidung {prep} {det} Hund war richtig.",
      preposition: "für",
      wrong_prepositions: ["an", "gegen", "um"],
      case: "accusative",
      verb_phrase: "Entscheidung für",
    }),
    "option_also_fits_noun",
  );
});

Deno.test("two-way prepositions: the use decides the case and must be open", () => {
  const wall = {
    sentence: "Ich hänge das Bild {prep} {det} Wand.",
    preposition: "an",
    wrong_prepositions: ["in", "mit", "zwischen"],
    noun: "Wand",
    noun_base: "die Wand",
    gender: "f",
    verb_phrase: null,
    use: "direction",
  } as const;
  const draft = { ...wall, wrong_prepositions: [...wall.wrong_prepositions] };
  assertEquals(check(draft, "case_two_way", "A2"), "ok");
  assertEquals(check({ ...draft, case: "dative" }, "case_two_way", "A2"), "wrong_case");
  assertEquals(check({ ...draft, use: null }, "case_two_way", "A2"), "unexpected_use");
  assertEquals(check(draft, "case_two_way", "A1"), "use_not_open");
  assertEquals(check(draft, "case_dative", "A2"), "preposition_not_in_syllabus");
});

Deno.test("noun forms: dative plural and genitive", () => {
  const forms = (text: string) => {
    const [topic, line] = text.split(": ");
    try {
      parseBank(`## ${topic}\n${line}`, syllabus);
      return "ok";
    } catch (error) {
      return (error as Error).message.split(": ")[1];
    }
  };
  assertEquals(forms("case_dative A1: Er spielt [mit den Kindern]. | aus seit um | die Kinder pl"), "ok");
  assertEquals(forms("case_dative A1: Er spielt [mit den Kinder]. | aus seit um | die Kinder pl"), "bad_noun_form");
  assertEquals(forms("case_genitive B1: Er bleibt [wegen des Regens]. | trotz statt laut | der Regen"), "ok");
  assertEquals(forms("case_genitive B1: Er bleibt [wegen des Regen]. | trotz statt laut | der Regen"), "bad_noun_form");
  assertEquals(forms("case_genitive B1: Er bleibt [wegen des Sturm]. | trotz statt laut | der Sturm"), "bad_noun_form");
  assertEquals(
    forms("case_genitive B1: Er nimmt [statt der Treppe] den Aufzug. | trotz wegen laut | die Treppe"),
    "case_not_unique",
  );
  assertEquals(forms("case_dative A1: Er spielt [mit den Ball]. | aus seit um | der Ball"), "wrong article");
});

Deno.test("the starting bank has 20 questions per open topic and level", () => {
  const rows = banks[0];
  assertEquals(rows.length, 400);
  const groups = Map.groupBy(rows, (r) => `${r.topic} ${r.level}`);
  assertEquals(groups.size, 20);
  for (const [name, group] of groups) assertEquals(group.length, 20, name);
});

Deno.test("the later banks have two questions for each verb and noun, at its own level", () => {
  const phrases = [...syllabus.verbs, ...syllabus.nouns];
  const groups = Map.groupBy([...banks[1], ...banks[2]], (r) => `${r.topic} ${r.verb_phrase}`);
  for (const [name, group] of groups) {
    assertEquals(group.length, 2, name);
    const phrase = phrases.find((p) => `${p.topic} ${p.phrase}` === name);
    for (const row of group) assertEquals(row.level, phrase?.from_level, name);
  }
});

Deno.test("no sentence appears twice in the banks", () => {
  const sentences = banks.flat().map((r) =>
    r.sentence.replace("{prep}", r.preposition).replace("{det}", r.determiner).toLowerCase()
  );
  assertEquals(sentences.filter((s, i) => sentences.indexOf(s) !== i), []);
});

Deno.test("every preposition, verb and noun of the syllabus is practised in the banks", () => {
  const rows = banks.flat();
  for (const p of syllabus.prepositions) {
    assert(rows.some((r) => r.topic === p.topic && r.preposition === p.preposition), p.preposition);
  }
  for (const v of [...syllabus.verbs, ...syllabus.nouns]) {
    assert(rows.some((r) => r.topic === v.topic && r.verb_phrase === v.phrase), v.phrase);
  }
});

Deno.test("every question has a meaning for its phrase", async () => {
  const meanings = await loadMeanings();
  const sentences = banks.flat().filter((r) => r.verb_phrase === null)
    .map((r) => r.sentence.replace("{prep}", r.preposition).replace("{det}", r.determiner));
  assertEquals(meanings.map((m) => m.sentence).sort(), sentences.sort());
  for (const { gloss } of [...syllabus.prepositions, ...syllabus.verbs, ...syllabus.nouns]) {
    assert(gloss.en && gloss.de && gloss.vi, JSON.stringify(gloss));
  }
  assertEquals(await Deno.readTextFile(MEANINGS_MIGRATION), meaningsSQL(meanings));
  assertEquals(await Deno.readTextFile(VIETNAMESE_MIGRATION), vietnameseSQL(meanings));
});

Deno.test("every sentence of the banks has an English and a Vietnamese translation", async () => {
  const translations = await loadTranslations();
  const sentences = banks.flat()
    .map((r) => r.sentence.replace("{prep}", r.preposition).replace("{det}", r.determiner));
  assertEquals(translations.map((t) => t.sentence).sort(), sentences.sort());
  for (const { sentence, en, vi } of translations) {
    // A question stays a question, which also catches a translation on the wrong line.
    assertEquals([en.endsWith("?"), vi.endsWith("?")], Array(2).fill(sentence.endsWith("?")), sentence);
  }
  assertEquals(await Deno.readTextFile(TRANSLATIONS_MIGRATION), translationsSQL(translations));
});

Deno.test("the bank migrations match the banks", async () => {
  for (const [i, bank] of BANKS.entries()) {
    assertEquals(await Deno.readTextFile(migrationURL(bank)), migrationSQL(bank, banks[i]), bank.migration);
  }
});

Deno.test("the app's syllabus copy and the rules in migration 0009 match the syllabus", async () => {
  const root = new URL("../../../../", import.meta.url);
  const canonical = await Deno.readTextFile(new URL("backend/practice/syllabus-v1.json", root));
  assertEquals(await Deno.readTextFile(new URL("ios/Randnotiz/Resources/syllabus-v1.json", root)), canonical);

  const taxonomy = JSON.parse(await Deno.readTextFile(new URL("backend/prompts/taxonomy-v1.json", root)));
  const known = new Set(taxonomy.rules.map((r: { id: string }) => r.id));
  const sql = await Deno.readTextFile(new URL("backend/supabase/migrations/0009_practice_noun_topic.sql", root));
  const inSQL = [...sql.matchAll(/^ {6}\('(\w+)', '([\w.]+)'\)/gm)].map((m) => `${m[1]} ${m[2]}`).sort();
  const expected = syllabus.topics.flatMap((t) => t.rules.map((r) => `${t.id} ${r}`)).sort();
  assertEquals(inSQL, expected);
  // Every topic has a row in the overview, also one without journal rules.
  const topicsInSQL = [...sql.matchAll(/^ {6}\('(\w+)'\)/gm)].map((m) => m[1]);
  assertEquals(topicsInSQL, syllabus.topics.map((t) => t.id));
  for (const topic of syllabus.topics) for (const rule of topic.rules) assert(known.has(rule), rule);
});
