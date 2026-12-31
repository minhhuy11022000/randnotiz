// What the model answers for a round of sentences, and what the app gets.

import { z } from "zod";

const resultSchema = z.strictObject({
  number: z.number().int(),
  corrected: z.string().refine((value) => value.trim().length > 0, { message: "must not be empty" }),
  meaning_ok: z.boolean(),
  natural_version: z.string(),
  explanation: z.string(),
});
const replySchema = z.strictObject({ results: z.array(resultSchema) });

/** The JSON schema sent to the model, for providers with structured outputs. */
export const replyJSONSchema = {
  type: "object",
  additionalProperties: false,
  required: ["results"],
  properties: {
    results: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        required: ["number", "corrected", "meaning_ok", "natural_version", "explanation"],
        properties: {
          number: { type: "integer" },
          corrected: { type: "string" },
          meaning_ok: { type: "boolean" },
          natural_version: { type: "string" },
          explanation: { type: "string" },
        },
      },
    },
  },
} as const;

/** One checked sentence, as the app gets it. */
export type SentenceFeedback = {
  corrected: string;
  spelling_ok: boolean;
  meaning_ok: boolean;
  natural_ok: boolean;
  /** null when the sentence already sounds natural. */
  natural_version: string | null;
  explanation: string;
};

export type ValidationOutcome =
  | { ok: true; results: SentenceFeedback[] }
  | { ok: false; reason: "invalid_json" | "schema_mismatch"; detail: string };

/**
 * Parses a raw model reply for these sentences. The detail names the failing path only, never
 * a value, so it can be logged without leaking what the learner wrote.
 *
 * Whether spelling and naturalness are fine follows from the sentences themselves, so the
 * marks can never contradict the texts next to them.
 */
export function validateReply(raw: string, sentences: string[]): ValidationOutcome {
  let json: unknown;
  try {
    json = JSON.parse(raw);
  } catch {
    return { ok: false, reason: "invalid_json", detail: "not JSON" };
  }
  const parsed = replySchema.safeParse(json);
  if (!parsed.success) {
    const issue = parsed.error.issues[0];
    return {
      ok: false,
      reason: "schema_mismatch",
      detail: `${issue?.path.join(".") || "(root)"}: ${issue?.code ?? "invalid"}`,
    };
  }
  const { results } = parsed.data;
  if (results.length !== sentences.length || results.some((result, index) => result.number !== index + 1)) {
    return { ok: false, reason: "schema_mismatch", detail: "results: wrong numbers" };
  }
  return {
    ok: true,
    results: results.map((result, index) => {
      const corrected = tidy(result.corrected);
      const natural = tidy(result.natural_version);
      const hasNatural = natural !== "" && natural !== corrected;
      return {
        corrected,
        spelling_ok: corrected === tidy(sentences[index]),
        meaning_ok: result.meaning_ok,
        natural_ok: !hasNatural,
        natural_version: hasNatural ? natural : null,
        explanation: result.explanation.trim(),
      };
    }),
  };
}

/** Spaces and Unicode forms that nobody sees must not count as a mistake. */
export function tidy(text: string): string {
  return text.normalize("NFC").replace(/\s+/g, " ").trim();
}
