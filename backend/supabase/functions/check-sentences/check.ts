// The check-sentences flow, free of Deno and Supabase globals so it can be tested with fakes.
// index.ts wires in the real store and model.

import type { CallModel } from "../_shared/model-adapter.ts";
import { ProviderError } from "../_shared/model-adapter.ts";
import { PROMPT_VERSION, SYSTEM_PROMPT } from "./prompt.ts";
import { replyJSONSchema, type SentenceFeedback, tidy, validateReply } from "./schema.ts";

export const MAX_ATTEMPTS = 2; // the first call and one retry
export const MAX_ITEMS = 5;
/** Characters per text. The app stops earlier; this only bounds the cost of a made-up request. */
export const MAX_LENGTH = 1000;

/** What claiming one of the day's checks answers. See claim_sentence_check() in migration 0017. */
export type CheckClaim = "claimed" | "used" | "in_progress" | "too_many_attempts" | "not_today";

/** Technical numbers only. Never a word or a sentence. */
export type CallLog = {
  userId: string;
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

export interface Store {
  /** The user id of a valid access token, or null. */
  userIdForToken(token: string): Promise<string | null>;
  claim(userId: string, day: string): Promise<CheckClaim>;
  /** Ends the claim. Only `checked` uses up one of the day's checks. */
  finish(userId: string, day: string, checked: boolean): Promise<void>;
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

const EXPLANATION_LANGUAGES = { en: "English", de: "German", vi: "Vietnamese" } as const;
const LEVELS = ["A1", "A2", "B1", "B2"] as const;

type Item = { word: string; meaning: string; sentence: string };
type Input = {
  day: string;
  language: keyof typeof EXPLANATION_LANGUAGES;
  level: typeof LEVELS[number];
  items: Item[];
};

export async function handleRequest(request: Request, deps: Deps): Promise<Response> {
  if (request.method !== "POST") return json(405, { error: "method_not_allowed" });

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

  const claim = await deps.store.claim(userId, input.day);
  if (claim !== "claimed") return unavailable(claim === "used" ? "daily_limit" : claim);

  let results: SentenceFeedback[] | null = null;
  try {
    results = await checkWithRetry(userId, input, deps);
  } finally {
    try {
      await deps.store.finish(userId, input.day, results !== null);
    } catch (error) {
      // The claim runs out by itself after two minutes. The learner still gets the answer.
      console.error("check-sentences: could not finish the claim", error);
    }
  }
  if (!results) return unavailable("invalid_response");
  return json(200, { status: "checked", results });
}

function parseBody(body: unknown): Input | null {
  if (typeof body !== "object" || body === null) return null;
  const { day, language, level, items } = body as Record<string, unknown>;
  if (typeof day !== "string" || !isDay(day)) return null;
  if (typeof language !== "string" || !Object.hasOwn(EXPLANATION_LANGUAGES, language)) return null;
  if (!LEVELS.includes(level as Input["level"])) return null;
  if (!Array.isArray(items) || items.length < 1 || items.length > MAX_ITEMS) return null;

  const parsed: Item[] = [];
  for (const item of items) {
    if (typeof item !== "object" || item === null) return null;
    const { word, meaning, sentence } = item as Record<string, unknown>;
    if (typeof word !== "string" || typeof meaning !== "string" || typeof sentence !== "string") return null;
    if ([word, meaning, sentence].some((text) => text.length > MAX_LENGTH)) return null;
    if (!word.trim() || !sentence.trim()) return null;
    parsed.push({ word: tidy(word), meaning: tidy(meaning), sentence: tidy(sentence) });
  }
  return { day, language: language as Input["language"], level: level as Input["level"], items: parsed };
}

function isDay(text: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(text)) return false;
  const date = new Date(`${text}T00:00:00Z`);
  return !Number.isNaN(date.getTime()) && date.toISOString().startsWith(text);
}

async function checkWithRetry(userId: string, input: Input, deps: Deps): Promise<SentenceFeedback[] | null> {
  const now = deps.now ?? (() => performance.now());
  const messages = [
    {
      role: "system" as const,
      content: SYSTEM_PROMPT
        .replaceAll("{{explanation_language}}", EXPLANATION_LANGUAGES[input.language])
        .replaceAll("{{level}}", input.level),
    },
    {
      role: "user" as const,
      content: JSON.stringify({ items: input.items.map((item, index) => ({ number: index + 1, ...item })) }),
    },
  ];

  for (let attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
    const started = now();
    const base = {
      userId,
      promptVersion: PROMPT_VERSION,
      provider: deps.provider,
      model: deps.model,
      attempt,
    };
    let log: Omit<CallLog, "latencyMs">;
    let results: SentenceFeedback[] | null = null;

    try {
      const reply = await deps.callModel(deps.provider, deps.model, messages, {
        jsonSchema: { name: "sentences_v1", schema: replyJSONSchema },
      });
      const validation = validateReply(reply.content, input.items.map((item) => item.sentence));
      const tokens = { inputTokens: reply.inputTokens, outputTokens: reply.outputTokens };
      if (validation.ok) {
        results = validation.results;
        log = { ...base, ...tokens, validationResult: "valid", errorDetail: null };
      } else {
        log = { ...base, ...tokens, validationResult: validation.reason, errorDetail: validation.detail };
      }
    } catch (error) {
      // Only ProviderError messages are known to be free of the learner's text.
      const detail = error instanceof ProviderError ? error.message : "unexpected error";
      if (!(error instanceof ProviderError)) console.error("check-sentences: model call failed", error);
      log = { ...base, inputTokens: null, outputTokens: null, validationResult: "provider_error", errorDetail: detail };
    }

    try {
      await deps.store.logCall({ ...log, latencyMs: Math.round(now() - started) });
    } catch (error) {
      console.error("check-sentences: could not write ai_call_logs", error);
    }
    if (results) return results;
  }
  return null;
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
