// Model adapter (development plan section 5.3).
//
// Application code calls callModel(provider, model, messages, options) and never
// names a provider. The provider and model come from environment config
// (AI_PROVIDER, AI_MODEL). To add a provider, add a case to `providers`.

export type ChatMessage = {
  role: "system" | "user" | "assistant";
  content: string;
};

export type ModelOptions = {
  /** A JSON schema the reply must follow. Providers that can enforce it do so. */
  jsonSchema?: { name: string; schema: Record<string, unknown> };
  temperature?: number;
  /** Aborts the call after this many milliseconds. */
  timeoutMs?: number;
};

export type ModelReply = {
  /** The raw text of the reply. Not yet parsed or validated. */
  content: string;
  inputTokens: number | null;
  outputTokens: number | null;
};

/** The provider answered with an error or could not be reached. Never contains entry text. */
export class ProviderError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "ProviderError";
  }
}

export type CallModel = (
  provider: string,
  model: string,
  messages: ChatMessage[],
  options?: ModelOptions,
) => Promise<ModelReply>;

type ProviderCall = (
  model: string,
  messages: ChatMessage[],
  options: ModelOptions,
  fetchImpl: typeof fetch,
  env: (name: string) => string | undefined,
) => Promise<ModelReply>;

/** Groq's OpenAI-compatible chat completions API. Needs the GROQ_API_KEY secret. */
const groq: ProviderCall = async (model, messages, options, fetchImpl, env) => {
  const apiKey = env("GROQ_API_KEY");
  if (!apiKey) throw new ProviderError("GROQ_API_KEY is not set");

  // Strict structured outputs only work on some Groq models. GROQ_JSON_MODE=json_object
  // switches to plain JSON mode for the others; the schema is then checked by us only.
  const jsonMode = env("GROQ_JSON_MODE") ?? "json_schema";
  const responseFormat = options.jsonSchema && jsonMode === "json_schema"
    ? {
      type: "json_schema",
      json_schema: { name: options.jsonSchema.name, strict: true, schema: options.jsonSchema.schema },
    }
    : { type: "json_object" };

  let response: Response;
  try {
    response = await fetchImpl("https://api.groq.com/openai/v1/chat/completions", {
      method: "POST",
      headers: { "Authorization": `Bearer ${apiKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        model,
        messages,
        temperature: options.temperature ?? 0.2,
        response_format: responseFormat,
      }),
      signal: AbortSignal.timeout(options.timeoutMs ?? 25_000),
    });
  } catch (error) {
    throw new ProviderError(error instanceof Error && error.name === "TimeoutError" ? "timeout" : "network error");
  }

  if (!response.ok) {
    // The body may echo the request, so only the status is kept.
    await response.body?.cancel();
    throw new ProviderError(`HTTP ${response.status}`);
  }

  // deno-lint-ignore no-explicit-any
  let body: any;
  try {
    body = await response.json();
  } catch {
    throw new ProviderError("unreadable response body");
  }
  const content = body?.choices?.[0]?.message?.content;
  if (typeof content !== "string") throw new ProviderError("no message content");
  return {
    content,
    inputTokens: body?.usage?.prompt_tokens ?? null,
    outputTokens: body?.usage?.completion_tokens ?? null,
  };
};

const providers: Record<string, ProviderCall> = { groq };

/** Builds a callModel bound to a fetch implementation and an environment, for tests. */
export function makeCallModel(
  fetchImpl: typeof fetch = fetch,
  env: (name: string) => string | undefined = (name) => Deno.env.get(name),
): CallModel {
  return async (provider, model, messages, options = {}) => {
    const call = providers[provider];
    if (!call) throw new ProviderError(`unknown provider "${provider}"`);
    return await call(model, messages, options, fetchImpl, env);
  };
}

export const callModel: CallModel = makeCallModel();
