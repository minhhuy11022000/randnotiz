// Run: cd backend/supabase/functions && deno test --allow-read correct-entry/
import { assert, assertEquals, assertFalse, assertRejects } from "@std/assert";
import { type CallModel, makeCallModel, type ModelReply, ProviderError } from "../_shared/model-adapter.ts";
import { type CallLog, countWords, type EntryRecord, handleRequest, type Store, type TurnClaim } from "./correct.ts";
import { CATEGORIES, correctionJSONSchema, type CorrectionResult } from "./schema.ts";
import { normalizeRule, RULES } from "../_shared/taxonomy.ts";

const USER = "0000000a-0000-4000-8000-00000000000a";
const OTHER = "0000000b-0000-4000-8000-00000000000b";
const ENTRY_ID = "e000000a-0000-4000-8000-00000000000a";
const TEXT = "Gestern ich habe mit meine Freundin gesprochen. Ich glaube dass es gut war.";

const VALID: CorrectionResult = {
  corrected_text: "Gestern habe ich mit meiner Freundin gesprochen. Ich glaube, dass es gut war.",
  corrections: [
    {
      category: "Wortstellung",
      rule_id: "wortstellung.v2",
      original: "Gestern ich habe",
      corrected: "Gestern habe ich",
      explanation: "In a main clause the verb comes second.",
    },
    {
      category: "Kasus",
      rule_id: "kasus.dativ.mit",
      original: "mit meine Freundin",
      corrected: "mit meiner Freundin",
      explanation: "„mit“ always takes the dative.",
    },
    {
      category: "other",
      rule_id: "zeichensetzung.komma.dass",
      original: "glaube dass",
      corrected: "glaube, dass",
      explanation: "A comma always comes before „dass“.",
    },
  ],
};

class FakeStore implements Store {
  entry: EntryRecord = {
    id: ENTRY_ID,
    userId: USER,
    originalText: TEXT,
    inputMethod: "typed",
    updatedAt: "2026-12-18T09:00:00.123456+00:00",
  };
  prompt: { id: string; systemPrompt: string } | null = {
    id: "v1",
    systemPrompt: "Explain in {{explanation_language}}.",
  };
  saveResult = true;
  saved: Parameters<Store["saveCorrection"]>[0][] = [];
  logs: CallLog[] = [];
  /** What claiming today's correction answers. */
  claim: TurnClaim = "claimed";
  claims: string[][] = [];
  releases: string[][] = [];

  userIdForToken(token: string) {
    return Promise.resolve(token === "good-token" ? USER : token === "other-token" ? OTHER : null);
  }
  loadEntry(entryId: string, userId: string) {
    return Promise.resolve(entryId === this.entry.id && userId === this.entry.userId ? this.entry : null);
  }
  loadActivePrompt() {
    return Promise.resolve(this.prompt);
  }
  claimTurn(userId: string, entryId: string) {
    this.claims.push([userId, entryId]);
    return Promise.resolve(this.claim);
  }
  releaseTurn(userId: string, entryId: string) {
    this.releases.push([userId, entryId]);
    return Promise.resolve();
  }
  saveCorrection(args: Parameters<Store["saveCorrection"]>[0]) {
    this.saved.push(args);
    return Promise.resolve(this.saveResult);
  }
  logCall(log: CallLog) {
    this.logs.push(log);
    return Promise.resolve();
  }
}

/** A model that returns the queued replies in order. A string is the reply text; an Error is thrown. */
function scriptedModel(replies: (string | Error)[]) {
  const calls: Parameters<CallModel>[] = [];
  const model: CallModel = (...args) => {
    calls.push(args);
    const next = replies.shift();
    if (next === undefined) throw new Error("no more scripted replies");
    if (next instanceof Error) return Promise.reject(next);
    return Promise.resolve<ModelReply>({ content: next, inputTokens: 100, outputTokens: 50 });
  };
  return { model, calls };
}

function request(body: unknown, token: string | null = "good-token") {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  if (token) headers.Authorization = `Bearer ${token}`;
  return new Request("http://localhost/correct-entry", {
    method: "POST",
    headers,
    body: typeof body === "string" ? body : JSON.stringify(body),
  });
}

async function run(
  store: FakeStore,
  replies: (string | Error)[],
  body: unknown = { entry_id: ENTRY_ID },
  token?: string | null,
) {
  const { model, calls } = scriptedModel(replies);
  const response = await handleRequest(request(body, token === undefined ? "good-token" : token), {
    store,
    callModel: model,
    provider: "groq",
    model: "test-model",
  });
  return { response, json: await response.json(), calls };
}

Deno.test("a valid response is stored and returned", async () => {
  const store = new FakeStore();
  const { response, json, calls } = await run(store, [JSON.stringify(VALID)]);

  assertEquals(response.status, 200);
  assertEquals(json, { status: "corrected", ...VALID, prompt_version: "v1" });
  assertEquals(calls.length, 1);
  assertEquals(calls[0][0], "groq");
  assertEquals(calls[0][1], "test-model");
  assertEquals(calls[0][2][0].content, "Explain in English.");
  assertEquals(calls[0][2][1].content, TEXT);

  assertEquals(store.saved.length, 1);
  const saved = store.saved[0];
  assertEquals(saved.entryId, ENTRY_ID);
  assertEquals(saved.expectedUpdatedAt, store.entry.updatedAt);
  assertEquals(saved.result, VALID);
  assertEquals(saved.events.length, 3);
  assertEquals(saved.events[0], {
    category: "Wortstellung",
    rule_id: "wortstellung.v2",
    entry_error_count: 3,
    entry_word_count: 13,
    input_method: "typed",
    possible_stt_artifact: false,
    transcript_edit_ratio: null,
    prompt_version: "v1",
  });

  assertEquals(store.logs.length, 1);
  assertEquals(store.logs[0].validationResult, "valid");
  assertEquals(store.logs[0].attempt, 1);
  assertEquals(store.logs[0].inputTokens, 100);
});

Deno.test("a malformed response is retried once, then the valid retry is stored", async () => {
  const store = new FakeStore();
  const { json, calls } = await run(store, ["not json", JSON.stringify(VALID)]);
  assertEquals(json.status, "corrected");
  assertEquals(calls.length, 2);
  assertEquals(store.logs.map((l) => [l.attempt, l.validationResult]), [[1, "invalid_json"], [2, "valid"]]);
  assertEquals(store.saved.length, 1);
});

Deno.test("two malformed responses return unavailable and write no correction", async () => {
  const store = new FakeStore();
  const wrongShape = JSON.stringify({ corrected_text: "x", corrections: [{ category: "Tempus" }] });
  const { response, json, calls } = await run(store, ["{", wrongShape]);
  assertEquals(response.status, 200);
  assertEquals(json, { status: "unavailable", reason: "invalid_response" });
  assertEquals(calls.length, 2);
  assertEquals(store.saved.length, 0);
  assertEquals(store.logs.map((l) => l.validationResult), ["invalid_json", "schema_mismatch"]);
  assertEquals(store.logs[1].errorDetail, "corrections.0.category: invalid_value");
});

Deno.test("provider errors are retried, then return unavailable", async () => {
  const store = new FakeStore();
  const { json } = await run(store, [new ProviderError("HTTP 429"), new ProviderError("timeout")]);
  assertEquals(json.status, "unavailable");
  assertEquals(store.logs.map((l) => [l.validationResult, l.errorDetail]), [
    ["provider_error", "HTTP 429"],
    ["provider_error", "timeout"],
  ]);
});

Deno.test("empty fields and extra keys fail validation", async () => {
  const emptyExplanation = structuredClone(VALID);
  emptyExplanation.corrections[0].explanation = "  ";
  const extraKey = { ...VALID, note: "hi" };
  const store = new FakeStore();
  const { json } = await run(store, [JSON.stringify(emptyExplanation), JSON.stringify(extraKey)]);
  assertEquals(json.status, "unavailable");
  assertEquals(store.logs.map((l) => l.validationResult), ["schema_mismatch", "schema_mismatch"]);
});

Deno.test("no correction text or entry text is ever logged", async () => {
  const store = new FakeStore();
  await run(store, ["Gestern ich habe, not JSON", JSON.stringify(VALID)]);
  const logged = JSON.stringify(store.logs);
  for (const fragment of ["Gestern", "Freundin", "meiner"]) assertFalse(logged.includes(fragment));
});

Deno.test("an entry saved again during the call is not overwritten", async () => {
  const store = new FakeStore();
  store.saveResult = false;
  const { json } = await run(store, [JSON.stringify(VALID)]);
  assertEquals(json, { status: "unavailable", reason: "entry_changed" });
});

Deno.test("no active prompt returns unavailable without calling the model", async () => {
  const store = new FakeStore();
  store.prompt = null;
  const { json, calls } = await run(store, []);
  assertEquals(json.status, "unavailable");
  assertEquals(calls.length, 0);
});

Deno.test("a stored correction uses up the day's turn", async () => {
  const store = new FakeStore();
  await run(store, [JSON.stringify(VALID)]);
  assertEquals(store.claims, [[USER, ENTRY_ID]]);
  assertEquals(store.releases, []);
});

for (
  const [claim, reason] of [
    ["used", "daily_limit"],
    ["in_progress", "in_progress"],
    ["too_many_attempts", "too_many_attempts"],
    ["not_today", "not_today"],
  ] as const
) {
  Deno.test(`a turn that is ${claim} never reaches the model`, async () => {
    const store = new FakeStore();
    store.claim = claim;
    const { response, json, calls } = await run(store, []);
    assertEquals(response.status, 200);
    assertEquals(json, { status: "unavailable", reason });
    assertEquals(calls.length, 0);
    assertEquals(store.saved.length, 0);
    // The turn belongs to another request, or is used up. It must not be given back.
    assertEquals(store.releases, []);
  });
}

Deno.test("a failed AI call gives the turn back", async () => {
  const store = new FakeStore();
  await run(store, [new ProviderError("HTTP 429"), "not json"]);
  assertEquals(store.releases, [[USER, ENTRY_ID]]);
});

Deno.test("a correction that could not be stored gives the turn back", async () => {
  const changed = new FakeStore();
  changed.saveResult = false;
  await run(changed, [JSON.stringify(VALID)]);
  assertEquals(changed.releases.length, 1);

  const broken = new FakeStore();
  broken.saveCorrection = () => Promise.reject(new Error("save_correction failed"));
  await assertRejects(() => run(broken, [JSON.stringify(VALID)]), Error, "save_correction failed");
  assertEquals(broken.releases.length, 1);
});

Deno.test("a turn that can't be given back doesn't hide the answer", async () => {
  const store = new FakeStore();
  store.releaseTurn = () => Promise.reject(new Error("offline"));
  const { json } = await run(store, ["{", "{"]);
  assertEquals(json, { status: "unavailable", reason: "invalid_response" });
});

Deno.test("callers without a valid token are rejected", async () => {
  for (const token of [null, "bad-token"]) {
    const store = new FakeStore();
    const { response, calls } = await run(store, [], { entry_id: ENTRY_ID }, token);
    assertEquals(response.status, 401);
    assertEquals(calls.length, 0);
  }
});

Deno.test("another user's entry is not found", async () => {
  const store = new FakeStore();
  const { response, calls } = await run(store, [], { entry_id: ENTRY_ID }, "other-token");
  assertEquals(response.status, 404);
  assertEquals(calls.length, 0);
});

Deno.test("bad bodies are rejected", async () => {
  for (
    const body of ["{", { entry_id: "nope" }, { entry_id: ENTRY_ID, language: "fr" }, {
      entry_id: ENTRY_ID,
      transcript_edit_ratio: -1,
    }]
  ) {
    const { response } = await run(new FakeStore(), [], body);
    assertEquals(response.status, 400);
  }
});

Deno.test("GET is not allowed", async () => {
  const response = await handleRequest(new Request("http://localhost/", { method: "GET" }), {
    store: new FakeStore(),
    callModel: scriptedModel([]).model,
    provider: "groq",
    model: "m",
  });
  assertEquals(response.status, 405);
});

Deno.test("Vietnamese explanations are asked for in the prompt", async () => {
  const store = new FakeStore();
  const { calls } = await run(store, [JSON.stringify(VALID)], { entry_id: ENTRY_ID, language: "vi" });
  assertEquals(calls[0][2][0].content, "Explain in Vietnamese.");
});

Deno.test("German explanations are asked for in the prompt", async () => {
  const store = new FakeStore();
  const { calls } = await run(store, [JSON.stringify(VALID)], { entry_id: ENTRY_ID, language: "de" });
  assertEquals(calls[0][2][0].content, "Explain in German.");
});

Deno.test("voice entries flag punctuation corrections and keep the edit ratio", async () => {
  const store = new FakeStore();
  store.entry = { ...store.entry, inputMethod: "voice" };
  await run(store, [JSON.stringify(VALID)], { entry_id: ENTRY_ID, transcript_edit_ratio: 0.12 });
  const events = store.saved[0].events;
  assertEquals(events.map((e) => e.possible_stt_artifact), [false, false, true]);
  assert(events.every((e) => e.input_method === "voice" && e.transcript_edit_ratio === 0.12));
});

Deno.test("countWords handles umlauts, ß and punctuation", () => {
  assertEquals(countWords("Heute bin ich müde, weil die Straße laut war."), 9);
  assertEquals(countWords("  "), 0);
});

Deno.test("the prompt in migration 0003 matches backend/prompts/correction-v1.md", async () => {
  const prompt = await Deno.readTextFile(new URL("../../../prompts/correction-v1.md", import.meta.url));
  const migration = await Deno.readTextFile(
    new URL("../../migrations/0003_correction_pipeline.sql", import.meta.url),
  );
  const inMigration = migration.match(/\$prompt\$([\s\S]*?)\$prompt\$/)?.[1];
  assertEquals(inMigration, prompt);
});

// ---------------------------------------------------------------------------
// Rule taxonomy and prompts v2 and v3
// ---------------------------------------------------------------------------

type TaxonomyRule = { id: string; category: string; name: { en: string; de: string; vi: string } };

const TAXONOMY_URL = new URL("../../../prompts/taxonomy-v1.json", import.meta.url);

async function readTaxonomy(): Promise<TaxonomyRule[]> {
  return JSON.parse(await Deno.readTextFile(TAXONOMY_URL)).rules;
}

Deno.test("the taxonomy has unique ids, known categories and a name in every language", async () => {
  const rules = await readTaxonomy();
  assertEquals(new Set(rules.map((r) => r.id)).size, rules.length);
  assertEquals(new Set(rules.map((r) => r.category)), new Set<string>(CATEGORIES));
  for (const rule of rules) assert(rule.name.en.trim() && rule.name.de.trim() && rule.name.vi.trim(), rule.id);
});

Deno.test("the function, the app and the model schema use the same taxonomy", async () => {
  const rules = await readTaxonomy();
  assertEquals(RULES.map((r) => ({ ...r })), rules.map(({ id, category }) => ({ id, category })));
  const appCopy = new URL("../../../../ios/Randnotiz/Resources/taxonomy-v1.json", import.meta.url);
  assertEquals(await Deno.readTextFile(appCopy), await Deno.readTextFile(TAXONOMY_URL));
  assertEquals(
    [...correctionJSONSchema.properties.corrections.items.properties.rule_id.enum],
    rules.map((r) => r.id),
  );
});

for (
  const [version, file] of [["v2", "0004_correction_prompt_v2.sql"], ["v3", "0005_correction_prompt_v3.sql"]]
) {
  Deno.test(`prompt ${version} lists every rule under its category and matches migration ${file}`, async () => {
    const prompt = await Deno.readTextFile(new URL(`../../../prompts/correction-${version}.md`, import.meta.url));
    const rules = await readTaxonomy();
    const list = CATEGORIES.map((category) =>
      `${category}:\n` + rules.filter((r) => r.category === category).map((r) => `- ${r.id}: ${r.name.en}\n`).join("")
    ).join("\n");
    assert(prompt.includes(`Rules by category:\n\n${list}`));
    assert(prompt.includes("{{explanation_language}}"));

    const migration = await Deno.readTextFile(
      new URL(`../../migrations/${file}`, import.meta.url),
    );
    assertEquals(migration.match(/\$prompt\$([\s\S]*?)\$prompt\$/)?.[1], prompt);
  });
}

Deno.test("every category has a catch-all that is in the taxonomy", () => {
  for (const category of CATEGORIES) {
    const { rule_id } = normalizeRule({ category, rule_id: "made.up" });
    assertEquals(RULES.find((r) => r.id === rule_id)?.category, category);
    assert(rule_id.endsWith("sonstiges"));
  }
});

Deno.test("a known rule decides the category, and made-up punctuation stays punctuation", () => {
  assertEquals(normalizeRule({ category: "Genus", rule_id: " Kasus.Dativ.Mit " }), {
    category: "Kasus",
    rule_id: "kasus.dativ.mit",
  });
  assertEquals(normalizeRule({ category: "Nebensatz", rule_id: "zeichensetzung.punkt" }), {
    category: "other",
    rule_id: "zeichensetzung.sonstiges",
  });
});

Deno.test("a made-up rule is normalized in the reply, the stored correction and the events", async () => {
  const reply = structuredClone(VALID);
  reply.corrections[1].rule_id = "kasus.dativ.nach.mit";
  const store = new FakeStore();
  const { json } = await run(store, [JSON.stringify(reply)]);
  assertEquals(json.corrections[1].rule_id, "kasus.sonstiges");
  assertEquals(store.saved[0].result.corrections[1].rule_id, "kasus.sonstiges");
  assertEquals(store.saved[0].events[1].rule_id, "kasus.sonstiges");
});

const JUNGLE: CorrectionResult["corrections"][number] = {
  category: "Rechtschreibung",
  rule_id: "rechtschreibung.sonstiges",
  original: "der Jungle",
  corrected: "im Dschungel",
  explanation: "Use the German word „Dschungel“.",
};

async function correctedJungle(originalText: string, corrections: CorrectionResult["corrections"]) {
  const store = new FakeStore();
  store.entry.originalText = originalText;
  const { json } = await run(store, [JSON.stringify({ corrected_text: "Im Dschungel.", corrections })]);
  assertEquals(store.saved[0].result.corrections, json.corrections);
  assertEquals(store.saved[0].events.length, json.corrections.length);
  assertEquals(store.saved[0].events[0].entry_error_count, json.corrections.length);
  return json.corrections;
}

Deno.test("a correction listed more often than its fragment occurs loses the surplus copies", async () => {
  const other = { ...JUNGLE, original: "draußend", corrected: "draußen" };
  // A reworded explanation is still the same correction.
  const copy = { ...JUNGLE, explanation: "Reworded." };
  assertEquals(await correctedJungle("Wir waren der Jungle und draußend.", [JUNGLE, other, copy]), [JUNGLE, other]);
});

Deno.test("a mistake made twice in the entry keeps both corrections", async () => {
  const text = "Wir waren der Jungle. Danach wieder der Jungle.";
  assertEquals(await correctedJungle(text, [JUNGLE, JUNGLE, JUNGLE]), [JUNGLE, JUNGLE]);
});

Deno.test("a misquoted fragment keeps one correction", async () => {
  assertEquals(await correctedJungle("Wir waren in Jungle.", [JUNGLE, JUNGLE]), [JUNGLE]);
});

Deno.test("two different corrections of the same fragment are both kept", async () => {
  const kasus = { ...JUNGLE, category: "Kasus" as const, rule_id: "kasus.wechselpraeposition" };
  assertEquals(await correctedJungle("Wir waren der Jungle.", [JUNGLE, kasus]), [JUNGLE, kasus]);
});

// ---------------------------------------------------------------------------
// Groq adapter
// ---------------------------------------------------------------------------

Deno.test("the Groq adapter sends a strict JSON schema and reads usage", async () => {
  let sent: { url: string; init: RequestInit } | null = null;
  const fakeFetch = ((url: string, init: RequestInit) => {
    sent = { url, init };
    return Promise.resolve(Response.json({
      choices: [{ message: { content: "{}" } }],
      usage: { prompt_tokens: 12, completion_tokens: 3 },
    }));
  }) as unknown as typeof fetch;
  const call = makeCallModel(fakeFetch, (name) => (name === "GROQ_API_KEY" ? "secret" : undefined));

  const reply = await call("groq", "openai/gpt-oss-120b", [{ role: "user", content: "hi" }], {
    jsonSchema: { name: "s", schema: { type: "object" } },
  });
  assertEquals(reply, { content: "{}", inputTokens: 12, outputTokens: 3 });
  assertEquals(sent!.url, "https://api.groq.com/openai/v1/chat/completions");
  assertEquals((sent!.init.headers as Record<string, string>).Authorization, "Bearer secret");
  const body = JSON.parse(sent!.init.body as string);
  assertEquals(body.model, "openai/gpt-oss-120b");
  assertEquals(body.response_format.type, "json_schema");
  assertEquals(body.response_format.json_schema.strict, true);
});

Deno.test("the Groq adapter falls back to JSON object mode when configured", async () => {
  let body: Record<string, unknown> = {};
  const fakeFetch = ((_url: string, init: RequestInit) => {
    body = JSON.parse(init.body as string);
    return Promise.resolve(Response.json({ choices: [{ message: { content: "{}" } }] }));
  }) as unknown as typeof fetch;
  const env = (name: string) => ({ GROQ_API_KEY: "k", GROQ_JSON_MODE: "json_object" } as Record<string, string>)[name];
  await makeCallModel(fakeFetch, env)("groq", "m", [], { jsonSchema: { name: "s", schema: {} } });
  assertEquals(body.response_format, { type: "json_object" });
});

Deno.test("the Groq adapter reports HTTP errors without the body, and a missing key", async () => {
  const fakeFetch =
    (() => Promise.resolve(new Response("echo of the entry", { status: 429 }))) as unknown as typeof fetch;
  const withKey = makeCallModel(fakeFetch, () => "k");
  const error = await withKey("groq", "m", []).catch((e) => e);
  assert(error instanceof ProviderError);
  assertEquals(error.message, "HTTP 429");

  const noKey = makeCallModel(fakeFetch, () => undefined);
  const missing = await noKey("groq", "m", []).catch((e) => e);
  assertEquals(missing.message, "GROQ_API_KEY is not set");

  const unknown = await withKey("openai", "m", []).catch((e) => e);
  assertEquals(unknown.message, 'unknown provider "openai"');
});
