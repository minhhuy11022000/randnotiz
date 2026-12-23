// The rules a correction can name, version 1 (development plan section 6).
// The canonical copy, with the rule names, is backend/prompts/taxonomy-v1.json. It lives
// outside the functions folder, so the ids are repeated here. A Deno test checks both.

export const RULES = [
  { id: "kasus.dativ.mit", category: "Kasus" },
  { id: "kasus.dativ.praeposition", category: "Kasus" },
  { id: "kasus.akkusativ.praeposition", category: "Kasus" },
  { id: "kasus.wechselpraeposition", category: "Kasus" },
  { id: "kasus.akkusativ.objekt", category: "Kasus" },
  { id: "kasus.dativ.objekt", category: "Kasus" },
  { id: "kasus.nominativ", category: "Kasus" },
  { id: "kasus.genitiv", category: "Kasus" },
  { id: "kasus.adjektivendung", category: "Kasus" },
  { id: "kasus.sonstiges", category: "Kasus" },
  { id: "genus.chen.neutrum", category: "Genus" },
  { id: "genus.endung.feminin", category: "Genus" },
  { id: "genus.artikel", category: "Genus" },
  { id: "genus.pronomen", category: "Genus" },
  { id: "genus.sonstiges", category: "Genus" },
  { id: "verbprep.praeposition", category: "Verb-Präposition" },
  { id: "verbprep.kasus", category: "Verb-Präposition" },
  { id: "verbprep.sonstiges", category: "Verb-Präposition" },
  { id: "wortstellung.v2", category: "Wortstellung" },
  { id: "wortstellung.satzklammer", category: "Wortstellung" },
  { id: "wortstellung.nicht", category: "Wortstellung" },
  { id: "wortstellung.angaben", category: "Wortstellung" },
  { id: "wortstellung.objekte", category: "Wortstellung" },
  { id: "wortstellung.sonstiges", category: "Wortstellung" },
  { id: "nebensatz.verb.ende", category: "Nebensatz" },
  { id: "nebensatz.konjunktion", category: "Nebensatz" },
  { id: "nebensatz.relativpronomen", category: "Nebensatz" },
  { id: "nebensatz.zu.infinitiv", category: "Nebensatz" },
  { id: "nebensatz.sonstiges", category: "Nebensatz" },
  { id: "perfekt.sein.bewegung", category: "Perfekt-Präteritum" },
  { id: "perfekt.haben", category: "Perfekt-Präteritum" },
  { id: "perfekt.partizip", category: "Perfekt-Präteritum" },
  { id: "praeteritum.form", category: "Perfekt-Präteritum" },
  { id: "perfekt.zeitform", category: "Perfekt-Präteritum" },
  { id: "perfekt.sonstiges", category: "Perfekt-Präteritum" },
  { id: "rechtschreibung.ss.eszett", category: "Rechtschreibung" },
  { id: "rechtschreibung.gross.klein", category: "Rechtschreibung" },
  { id: "rechtschreibung.umlaut", category: "Rechtschreibung" },
  { id: "rechtschreibung.zusammen.getrennt", category: "Rechtschreibung" },
  { id: "rechtschreibung.das.dass", category: "Rechtschreibung" },
  { id: "rechtschreibung.sonstiges", category: "Rechtschreibung" },
  { id: "zeichensetzung.komma.dass", category: "other" },
  { id: "zeichensetzung.komma.nebensatz", category: "other" },
  { id: "zeichensetzung.sonstiges", category: "other" },
  { id: "verb.konjugation", category: "other" },
  { id: "nomen.plural", category: "other" },
  { id: "reflexivpronomen", category: "other" },
  { id: "artikel.fehlt", category: "other" },
  { id: "wortwahl", category: "other" },
  { id: "sonstiges", category: "other" },
] as const;

const categoryByRule = new Map<string, string>(RULES.map((rule) => [rule.id, rule.category]));

/** Used when the model names a rule that is not in the list. */
const CATCH_ALL: Record<string, string> = {
  "Kasus": "kasus.sonstiges",
  "Genus": "genus.sonstiges",
  "Verb-Präposition": "verbprep.sonstiges",
  "Wortstellung": "wortstellung.sonstiges",
  "Nebensatz": "nebensatz.sonstiges",
  "Perfekt-Präteritum": "perfekt.sonstiges",
  "Rechtschreibung": "rechtschreibung.sonstiges",
  "other": "sonstiges",
};

/**
 * Makes a correction agree with the taxonomy: a known rule decides its category, and an
 * unknown rule becomes the catch-all of its category. The correction itself is still
 * useful to the learner, so a made-up rule id is never a reason to drop it.
 */
export function normalizeRule<T extends { category: string; rule_id: string }>(correction: T): T {
  const ruleId = correction.rule_id.trim().toLowerCase();
  const category = categoryByRule.get(ruleId);
  if (category) return { ...correction, rule_id: ruleId, category };
  // Keeps the prefix that marks possible dictation artifacts.
  if (ruleId.startsWith("zeichensetzung.")) {
    return { ...correction, rule_id: "zeichensetzung.sonstiges", category: "other" };
  }
  return { ...correction, rule_id: CATCH_ALL[correction.category] ?? "sonstiges" };
}
