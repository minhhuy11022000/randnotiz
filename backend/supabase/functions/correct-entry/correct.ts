// The correct-entry flow (development plan section 5.3), free of Deno and Supabase
// globals so it can be tested with fakes. index.ts wires in the real store and model.

import type { CallModel } from "../_shared/model-adapter.ts";
import { ProviderError } from "../_shared/model-adapter.ts";
import { correctionJSONSchema, type CorrectionResult, validateReply } from "./schema.ts";

export const MAX_ATTEMPTS = 2; // the first call and one retry

export type EntryRecord = {
  id: string;
  userId: string;
  originalText: string;
  inputMethod: "typed" | "voice";
  /** Exactly as stored, so save_correction can detect a newer save. */
  updatedAt: string;
};

export type PromptVersion = { id: string; systemPrompt: string };

export type ErrorEventInput = {
  category: string;
  rule_id: string;
  entry_error_count: number;
  entry_word_count: number;
  input_method: "typed" | "voice";
  possible_stt_artifact: boolean;
  transcript_edit_ratio: number | null;
  prompt_version: string;
};

export type CallLog = {
  userId: string;
  entryId: string;
  promptVersion: string;
  provider: string;
  model: string;
  attempt: number;
  inputTokens: number | null;
  outputTokens: number | null;
  latencyMs: number;
  validationResult: "valid" | "invalid_json" | "schema_mismatch" | "provider_error";
  errorDetail: string | null;
};

/** What claiming the day's correction answers. See claim_correction_turn() in migration 0015. */
export type TurnClaim = "claimed" | "used" | "in_progress" | "too_many_attempts" | "not_today";

export interface Store {
  /** The user id of a valid access token, or null. */
  userIdForToken(token: string): Promise<string | null>;
  /** The entry, only if it belongs to the user. */
  loadEntry(entryId: string, userId: string): Promise<EntryRecord | null>;
  loadActivePrompt(): Promise<PromptVersion | null>;
  /** Takes one of the user's two corrections for the entry's day. Ask before calling the model. */
  claimTurn(userId: string, entryId: string): Promise<TurnClaim>;
  /** Gives the turn back when no correction was stored. saveCorrection uses it up. */
  releaseTurn(userId: string, entryId: string): Promise<void>;
  /** Returns false when the entry changed since it was loaded. */
  saveCorrection(args: {
    entryId: string;
    expectedUpdatedAt: string;
    result: CorrectionResult;
    events: ErrorEventInput[];
  }): Promise<boolean>;
  logCall(log: CallLog): Promise<void>;
}

export type Deps = {
  store: Store;
  callModel: CallModel;
  provider: string;
  model: string;
  /** Milliseconds, for latency. */
  now?: () => number;
};

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export async function handleRequest(request: Request, deps: Deps): Promise<Response> {
  if (request.method !== "POST") return json(405, { error: "method_not_allowed" });

  // 1. Verify the caller.
  const token = request.headers.get("Authorization")?.match(/^Bearer\s+(.+)$/i)?.[1];
  const userId = token ? await deps.store.userIdForToken(token) : null;
  if (!userId) return json(401, { error: "unauthorized" });

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: "bad_request" });
  }
  const input = parseBody(body);
  if (!input) return json(400, { error: "bad_request" });

  const entry = await deps.store.loadEntry(input.entryId, userId);
  if (!entry) return json(404, { error: "not_found" });

  // 2. Load the active prompt.
  const prompt = await deps.store.loadActivePrompt();
  if (!prompt) {
    console.error("correct-entry: no active prompt version");
    return unavailable("no_prompt");
  }

  // 3. Two corrections per person per day.
  const claim = await deps.store.claimTurn(userId, entry.id);
  if (claim !== "claimed") return unavailable(claim === "used" ? "daily_limit" : claim);

  let saved = false;
  try {
    // 4 and 5. Call the model and validate, with one retry.
    const result = await correctWithRetry(entry, prompt, input.language, deps);
    if (!result) return unavailable("invalid_response"); // 6.

    // 7. Store the correction and its error events. This uses up the turn.
    const events = buildErrorEvents(entry, result, prompt.id, input.transcriptEditRatio);
    saved = await deps.store.saveCorrection({
      entryId: entry.id,
      expectedUpdatedAt: entry.updatedAt,
      result,
      events,
    });
    if (!saved) return unavailable("entry_changed");

    // 8. Return it.
    return json(200, {
      status: "corrected",
      corrected_text: result.corrected_text,
      corrections: result.corrections,
      prompt_version: prompt.id,
    });
  } finally {
    if (!saved) await safeRelease(deps.store, userId, entry.id);
  }
}

async function safeRelease(store: Store, userId: string, entryId: string) {
  try {
    await store.releaseTurn(userId, entryId);
  } catch (error) {
    // The claim runs out by itself after two minutes.
    console.error("correct-entry: could not release the turn", error);
  }
}

/** Languages the explanations can be written in, by request code. */
const EXPLANATION_LANGUAGES = { en: "English", de: "German", vi: "Vietnamese" } as const;
type ExplanationLanguage = keyof typeof EXPLANATION_LANGUAGES;

function isExplanationLanguage(value: unknown): value is ExplanationLanguage {
  return typeof value === "string" && Object.hasOwn(EXPLANATION_LANGUAGES, value);
}

type Input = { entryId: string; language: ExplanationLanguage; transcriptEditRatio: number | null };

function parseBody(body: unknown): Input | null {
  if (typeof body !== "object" || body === null) return null;
  const { entry_id, language, transcript_edit_ratio } = body as Record<string, unknown>;
  if (typeof entry_id !== "string" || !UUID.test(entry_id)) return null;
  if (language !== undefined && !isExplanationLanguage(language)) return null;
  const ratio = transcript_edit_ratio ?? null;
  if (ratio !== null && (typeof ratio !== "number" || !Number.isFinite(ratio) || ratio < 0)) return null;
  return { entryId: entry_id, language: language ?? "en", transcriptEditRatio: ratio };
}

async function correctWithRetry(
  entry: EntryRecord,
  prompt: PromptVersion,
  language: ExplanationLanguage,
  deps: Deps,
): Promise<CorrectionResult | null> {
  const now = deps.now ?? (() => performance.now());
  const messages = [
    {
      role: "system" as const,
      content: prompt.systemPrompt.replaceAll(
        "{{explanation_language}}",
        EXPLANATION_LANGUAGES[language],
      ),
    },
    { role: "user" as const, content: entry.originalText },
  ];

  for (let attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
    const started = now();
    let log: Omit<CallLog, "latencyMs">;
    let result: CorrectionResult | null = null;
    const base = {
      userId: entry.userId,
      entryId: entry.id,
      promptVersion: prompt.id,
      provider: deps.provider,
      model: deps.model,
      attempt,
    };

    try {
      const reply = await deps.callModel(deps.provider, deps.model, messages, {
        jsonSchema: { name: "correction_v1", schema: correctionJSONSchema },
      });
      const validation = validateReply(reply.content);
      const tokens = { inputTokens: reply.inputTokens, outputTokens: reply.outputTokens };
      if (validation.ok) {
        result = dropSurplusCopies(validation.result, entry.originalText);
        log = { ...base, ...tokens, validationResult: "valid", errorDetail: null };
      } else {
        log = { ...base, ...tokens, validationResult: validation.reason, errorDetail: validation.detail };
      }
    } catch (error) {
      // Only ProviderError messages are known to be free of entry text.
      const detail = error instanceof ProviderError ? error.message : "unexpected error";
      if (!(error instanceof ProviderError)) console.error("correct-entry: model call failed", error);
      log = { ...base, inputTokens: null, outputTokens: null, validationResult: "provider_error", errorDetail: detail };
    }

    await safeLog(deps.store, { ...log, latencyMs: Math.round(now() - started) });
    if (result) return result;
  }
  return null;
}

/**
 * The model sometimes lists one mistake several times. Keeps at most as many copies of a
 * correction as its fragment occurs in the entry, so a mistake made twice still counts twice.
 * A fragment that isn't found (misquoted by the model) keeps one copy.
 */
function dropSurplusCopies(result: CorrectionResult, originalText: string): CorrectionResult {
  const text = originalText.normalize("NFC");
  const kept = new Map<string, number>();
  const corrections = result.corrections.filter(({ rule_id, original, corrected }) => {
    // The same identity as Correction.id in the app. Explanations may be worded differently.
    const key = JSON.stringify([rule_id, original, corrected]);
    const count = kept.get(key) ?? 0;
    const occurrences = text.split(original.normalize("NFC")).length - 1;
    if (count >= Math.max(occurrences, 1)) return false;
    kept.set(key, count + 1);
    return true;
  });
  return { ...result, corrections };
}

async function safeLog(store: Store, log: CallLog) {
  try {
    await store.logCall(log);
  } catch (error) {
    // A missing log row must not cost the user their correction.
    console.error("correct-entry: could not write ai_call_logs", error);
  }
}

export function buildErrorEvents(
  entry: EntryRecord,
  result: CorrectionResult,
  promptVersion: string,
  transcriptEditRatio: number | null,
): ErrorEventInput[] {
  const wordCount = countWords(entry.originalText);
  const isVoice = entry.inputMethod === "voice";
  return result.corrections.map((correction) => ({
    category: correction.category,
    rule_id: correction.rule_id,
    entry_error_count: result.corrections.length,
    entry_word_count: wordCount,
    input_method: entry.inputMethod,
    // Dictation adds or drops punctuation on its own, so those may not be the learner's mistakes.
    possible_stt_artifact: isVoice && correction.rule_id.startsWith("zeichensetzung."),
    transcript_edit_ratio: isVoice ? transcriptEditRatio : null,
    prompt_version: promptVersion,
  }));
}

/** Words as letters and digits, with inner apostrophes or hyphens. Close to the app's WordCounter. */
export function countWords(text: string): number {
  return text.match(/[\p{L}\p{N}]+(?:['’-][\p{L}\p{N}]+)*/gu)?.length ?? 0;
}

function unavailable(reason: string): Response {
  return json(200, { status: "unavailable", reason });
}

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}
