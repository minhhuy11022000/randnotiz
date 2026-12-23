// Correction output schema, version 1 (development plan section 5.3).
// The iOS client checks the same rules in CorrectionResponseValidator.swift.

import { z } from "zod";
import { normalizeRule, RULES } from "../_shared/taxonomy.ts";

export const CATEGORIES = [
  "Kasus",
  "Genus",
  "Verb-Präposition",
  "Wortstellung",
  "Nebensatz",
  "Perfekt-Präteritum",
  "Rechtschreibung",
  "other",
] as const;

const nonEmpty = z.string().refine((value) => value.trim().length > 0, { message: "must not be empty" });

export const correctionSchema = z.strictObject({
  category: z.enum(CATEGORIES),
  rule_id: nonEmpty,
  original: nonEmpty,
  corrected: nonEmpty,
  explanation: nonEmpty,
});

export const correctionResultSchema = z.strictObject({
  corrected_text: nonEmpty,
  corrections: z.array(correctionSchema),
});

export type Correction = z.infer<typeof correctionSchema>;
export type CorrectionResult = z.infer<typeof correctionResultSchema>;

/** The JSON schema sent to the model, for providers with structured outputs. */
export const correctionJSONSchema = {
  type: "object",
  additionalProperties: false,
  required: ["corrected_text", "corrections"],
  properties: {
    corrected_text: { type: "string" },
    corrections: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        required: ["category", "rule_id", "original", "corrected", "explanation"],
        properties: {
          category: { type: "string", enum: [...CATEGORIES] },
          rule_id: { type: "string", enum: RULES.map((rule) => rule.id) },
          original: { type: "string" },
          corrected: { type: "string" },
          explanation: { type: "string" },
        },
      },
    },
  },
} as const;

export type ValidationOutcome =
  | { ok: true; result: CorrectionResult }
  | { ok: false; reason: "invalid_json" | "schema_mismatch"; detail: string };

/**
 * Parses and validates a raw model reply. The detail names the failing path only,
 * never a value, so it can be logged without leaking entry text.
 * Rule ids come back normalized to the taxonomy.
 */
export function validateReply(raw: string): ValidationOutcome {
  let json: unknown;
  try {
    json = JSON.parse(raw);
  } catch {
    return { ok: false, reason: "invalid_json", detail: "not JSON" };
  }
  const parsed = correctionResultSchema.safeParse(json);
  if (!parsed.success) {
    const issue = parsed.error.issues[0];
    const path = issue?.path.join(".") || "(root)";
    return { ok: false, reason: "schema_mismatch", detail: `${path}: ${issue?.code ?? "invalid"}` };
  }
  const result = { ...parsed.data, corrections: parsed.data.corrections.map(normalizeRule) };
  return { ok: true, result };
}
