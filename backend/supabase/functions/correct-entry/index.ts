// Supabase Edge Function: correct-entry (development plan section 5.3).
//
// POST { "entry_id": uuid, "language"?: "en" | "de" | "vi", "transcript_edit_ratio"?: number }
// with the user's access token in Authorization: Bearer <token>.
//
// Config (Edge Function secrets):
//   GROQ_API_KEY   required while AI_PROVIDER is groq. Never in the app.
//   AI_PROVIDER    default "groq"
//   AI_MODEL       default DEFAULT_MODEL below
//   GROQ_JSON_MODE "json_schema" (default) or "json_object" for models without strict outputs
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by Supabase.

import { createClient } from "@supabase/supabase-js";
import { callModel } from "../_shared/model-adapter.ts";
import { handleRequest } from "./correct.ts";
import { SupabaseStore } from "./store.ts";

const DEFAULT_PROVIDER = "groq";
const DEFAULT_MODEL = "openai/gpt-oss-120b";

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false, autoRefreshToken: false } },
);

const store = new SupabaseStore(admin, "correct-entry");

Deno.serve(async (request) => {
  try {
    return await handleRequest(request, {
      store,
      callModel,
      provider: Deno.env.get("AI_PROVIDER") ?? DEFAULT_PROVIDER,
      model: Deno.env.get("AI_MODEL") ?? DEFAULT_MODEL,
    });
  } catch (error) {
    // Store errors carry only codes, never entry text.
    console.error("correct-entry: unexpected failure", error);
    return Response.json({ error: "internal" }, { status: 500 });
  }
});
