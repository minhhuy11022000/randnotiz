// Supabase Edge Function: check-sentences (docs/plans/3-sentence-practice.md).
//
// POST { "day": "2026-12-31", "language": "en" | "de" | "vi", "level": "A1" … "B2",
//        "items": [{ "word", "meaning", "sentence" }] }   1 to 5 items
// with the user's access token in Authorization: Bearer <token>.
//
// Uses the same secrets as correct-entry (GROQ_API_KEY, AI_PROVIDER, AI_MODEL, GROQ_JSON_MODE).

import { createClient } from "@supabase/supabase-js";
import { callModel } from "../_shared/model-adapter.ts";
import { handleRequest } from "./check.ts";
import { SupabaseStore } from "./store.ts";

const DEFAULT_PROVIDER = "groq";
const DEFAULT_MODEL = "openai/gpt-oss-120b";

const store = new SupabaseStore(createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false, autoRefreshToken: false } },
));

Deno.serve(async (request) => {
  try {
    return await handleRequest(request, {
      store,
      callModel,
      provider: Deno.env.get("AI_PROVIDER") ?? DEFAULT_PROVIDER,
      model: Deno.env.get("AI_MODEL") ?? DEFAULT_MODEL,
    });
  } catch (error) {
    // Store errors carry only codes, never what the learner wrote.
    console.error("check-sentences: unexpected failure", error);
    return Response.json({ error: "internal" }, { status: 500 });
  }
});
