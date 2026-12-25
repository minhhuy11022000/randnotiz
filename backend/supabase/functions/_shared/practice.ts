// Practice questions (docs/plans/2-practice-tab-spec.md, sections 3.3 and 5.3): the article
// forms, and every check that needs no AI. The case of an answer is never taken on trust,
// neither from the AI nor from a hand-written question: it is worked out here.

export type Level = "A1" | "A2" | "B1" | "B2";
export type Case = "accusative" | "dative" | "genitive";
export type Gender = "m" | "f" | "n";
export type TwoWayUse = "direction" | "place" | "time";

/** What a preposition, verb or noun means, in each interface language of the app. */
export type Gloss = { en: string; de: string; vi: string };

export type Syllabus = {
  levels: Level[];
  two_way_uses: Record<TwoWayUse, Level>;
  topics: { id: string; kind: "case" | "verb" | "noun"; case: Case | null; from_level: Level; rules: string[] }[];
  prepositions: { preposition: string; topic: string; from_level: Level; gloss: Gloss }[];
  verbs: {
    phrase: string;
    verb: string;
    preposition: string;
    topic: string;
    from_level: Level;
    gloss: Gloss;
  }[];
  /** Nouns with a fixed preposition. The case belongs to the noun, not to the topic. */
  nouns: {
    phrase: string;
    noun: string;
    preposition: string;
    case: Case;
    topic: string;
    from_level: Level;
    gloss: Gloss;
  }[];
};

/** A question as the generator or a person writes it. */
export type QuestionDraft = {
  /** Has "{prep} {det} " once, followed by the noun. */
  sentence: string;
  preposition: string;
  wrong_prepositions: string[];
  /** Dictionary form of the article. */
  article: string;
  /** The noun as it stands in the sentence. */
  noun: string;
  /** Nominative with the definite article: "der Bus", "die Kinder". */
  noun_base: string;
  gender: Gender;
  plural: boolean;
  case: Case;
  use: TwoWayUse | null;
  /** "warten auf", or "Mitleid mit" in the noun topic. */
  verb_phrase: string | null;
};

/** The columns of public.practice_questions that describe a question. */
export type QuestionRow = {
  topic: string;
  level: Level;
  sentence: string;
  preposition: string;
  preposition_options: string[];
  determiner: string;
  determiner_options: string[];
  article: string;
  noun_base: string;
  gender: Gender;
  plural: boolean;
  grammatical_case: Case;
  two_way_use: TwoWayUse | null;
  verb_phrase: string | null;
};

export const ARTICLES = ["der", "ein", "mein", "dein", "sein", "ihr", "unser"] as const;

type FormCase = "nominative" | Case;
const CASES: FormCase[] = ["nominative", "accusative", "dative", "genitive"];
type Column = Gender | "pl";

const DEFINITE: Record<Column, string[]> = {
  m: ["der", "den", "dem", "des"],
  f: ["die", "die", "der", "der"],
  n: ["das", "das", "dem", "des"],
  pl: ["die", "die", "den", "der"],
};
/** Endings of ein, mein, dein … */
const ENDINGS: Record<Column, string[]> = {
  m: ["", "en", "em", "es"],
  f: ["e", "e", "er", "er"],
  n: ["", "", "em", "es"],
  pl: ["e", "e", "en", "er"],
};

/** The form of an article, or null when it does not exist ("ein" has no plural). */
export function articleForm(article: string, gender: Gender, plural: boolean, formCase: FormCase): string | null {
  const column: Column = plural ? "pl" : gender;
  const index = CASES.indexOf(formCase);
  if (article === "der") return DEFINITE[column][index];
  if (!(ARTICLES as readonly string[]).includes(article) || (article === "ein" && plural)) return null;
  return article + ENDINGS[column][index];
}

/**
 * The three forms offered in step 2, in alphabetical order: the noun's own forms, filled up
 * from the article's other forms. For a genitive answer the dative is left out, because many
 * speakers use it after "wegen" and "trotz".
 */
export function articleOptions(article: string, gender: Gender, plural: boolean, answerCase: Case): string[] {
  const form = (c: FormCase) => articleForm(article, gender, plural, c)!;
  const answer = form(answerCase);
  const own = [answer, form("nominative"), form("accusative")];
  const banned = answerCase === "genitive" ? form("dative") : null;
  if (!banned) own.push(form("dative"));
  const rest = article === "der" ? ["der", "den", "dem", "das"] : ["en", "em", "er", "e"].map((e) => article + e);
  const options = [...new Set([...own, ...rest])].filter((o) => o === answer || o !== banned);
  return options.slice(0, 3).sort();
}

export const WORD_LIMIT: Record<Level, number> = { A1: 14, A2: 14, B1: 20, B2: 20 };

export type CheckResult = { ok: true; row: QuestionRow } | { ok: false; reason: string };

/** Checks a draft against the syllabus and works out the article and the options. */
export function checkDraft(draft: QuestionDraft, topicId: string, level: Level, syllabus: Syllabus): CheckResult {
  const fail = (reason: string): CheckResult => ({ ok: false, reason });
  const reached = (from: Level) => syllabus.levels.indexOf(from) <= syllabus.levels.indexOf(level);

  const topic = syllabus.topics.find((t) => t.id === topicId);
  if (!topic || !reached(topic.from_level)) return fail("topic_not_open");

  // The sentence.
  const parts = draft.sentence.split("{prep} {det} ");
  if (parts.length !== 2 || /[{}]/.test(parts.join(""))) return fail("bad_gaps");
  if (parts[0].trim() === "" || /[.!?]\s*$/.test(parts[0])) return fail("gap_starts_sentence");
  const afterNoun = parts[1].slice(draft.noun.length);
  if (draft.noun === "" || !parts[1].startsWith(draft.noun) || !/^[\s.,!?;:]/.test(afterNoun)) {
    return fail("noun_not_after_gaps");
  }
  if (!/[.!?]$/.test(draft.sentence) || draft.sentence.trim() !== draft.sentence) return fail("bad_sentence_end");
  if (draft.sentence.split(/\s+/).length > WORD_LIMIT[level]) return fail("too_long");

  // Preposition, verb or noun, and case.
  let expectedCase = topic.case ?? (draft.use === "direction" ? "accusative" : "dative");
  if (topic.kind === "verb") {
    const verb = syllabus.verbs.find((v) => v.phrase === draft.verb_phrase && v.topic === topicId);
    if (!verb || !reached(verb.from_level)) return fail("verb_not_in_syllabus");
    if (verb.preposition !== draft.preposition) return fail("wrong_preposition_for_verb");
    if (draft.use !== null) return fail("unexpected_use");
    // "sich freuen auf" and "sich freuen über" may both fit.
    const others = syllabus.verbs.filter((v) => v.verb === verb.verb && v !== verb).map((v) => v.preposition);
    if (draft.wrong_prepositions.some((p) => others.includes(p))) return fail("option_also_fits_verb");
  } else if (topic.kind === "noun") {
    const noun = syllabus.nouns.find((n) => n.phrase === draft.verb_phrase && n.topic === topicId);
    if (!noun || !reached(noun.from_level)) return fail("noun_not_in_syllabus");
    if (noun.preposition !== draft.preposition) return fail("wrong_preposition_for_noun");
    if (draft.use !== null) return fail("unexpected_use");
    // "Entscheidung für" and "Entscheidung gegen" may both fit.
    const others = syllabus.nouns.filter((n) => n.noun === noun.noun && n !== noun).map((n) => n.preposition);
    if (draft.wrong_prepositions.some((p) => others.includes(p))) return fail("option_also_fits_noun");
    expectedCase = noun.case;
  } else {
    const entry = syllabus.prepositions.find((p) => p.preposition === draft.preposition && p.topic === topicId);
    if (!entry || !reached(entry.from_level)) return fail("preposition_not_in_syllabus");
    if (draft.verb_phrase !== null) return fail("unexpected_verb");
    if ((topic.case === null) !== (draft.use !== null)) return fail("unexpected_use");
    if (draft.use !== null && !reached(syllabus.two_way_uses[draft.use])) return fail("use_not_open");
  }
  if (draft.case !== expectedCase) return fail("wrong_case");

  // The noun.
  const baseArticle = articleForm("der", draft.gender, draft.plural, "nominative");
  const [article, ...base] = draft.noun_base.split(" ");
  if (article !== baseArticle || base.length !== 1) return fail("bad_noun_base");
  if (!nounFormIsPossible(draft.noun, base[0], draft)) return fail("bad_noun_form");

  // The options.
  const known = new Set(syllabus.prepositions.map((p) => p.preposition));
  const options = new Set([draft.preposition, ...draft.wrong_prepositions]);
  if (draft.wrong_prepositions.length !== 3 || options.size !== 4) return fail("bad_preposition_options");
  if ([...options].some((p) => !known.has(p))) return fail("unknown_preposition");
  const determiner = articleForm(draft.article, draft.gender, draft.plural, draft.case);
  if (!determiner) return fail("bad_article");
  // "statt" can also be a conjunction ("statt die Treppe"), so only a noun that shows its
  // genitive ("statt des Aufzugs") has one right article.
  if (draft.preposition === "statt" && draft.noun === base[0]) return fail("case_not_unique");

  return {
    ok: true,
    row: {
      topic: topicId,
      level,
      sentence: draft.sentence,
      preposition: draft.preposition,
      preposition_options: [...options].sort(),
      determiner,
      determiner_options: articleOptions(draft.article, draft.gender, draft.plural, draft.case),
      article: draft.article,
      noun_base: draft.noun_base,
      gender: draft.gender,
      plural: draft.plural,
      grammatical_case: draft.case,
      two_way_use: draft.use,
      verb_phrase: draft.verb_phrase,
    },
  };
}

/** Catches "mit den Kinder" and "wegen des Regen". It does not know every irregular noun. */
function nounFormIsPossible(noun: string, base: string, d: Pick<QuestionDraft, "gender" | "plural" | "case">): boolean {
  if (d.plural) {
    if (d.case !== "dative") return noun === base;
    return /[ns]$/.test(base) ? noun === base : noun === base + "n";
  }
  if (d.gender === "f") return noun === base;
  const weak = [base + "n", base + "en"]; // der Kollege, den Kollegen
  if (d.case === "genitive") return [base + "s", base + "es", base + "ses", ...weak].includes(noun);
  return noun === base || weak.includes(noun);
}
