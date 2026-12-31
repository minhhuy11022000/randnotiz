// Run: cd backend/supabase/functions/check-sentences && deno test --allow-read .
import { assert, assertEquals, assertFalse } from "@std/assert";
import { type CallModel, type ModelReply, ProviderError } from "../_shared/model-adapter.ts";
import { type CallLog, type CheckClaim, handleRequest, MAX_LENGTH, type Store } from "./check.ts";
import { SYSTEM_PROMPT } from "./prompt.ts";

const USER = "0000000a-0000-4000-8000-00000000000a";
const BODY = {
  day: "2026-12-31",
  language: "vi",
  level: "B1",
  items: [
    { word: "jdm Bescheid geben", meaning: "to let sb know", sentence: "Ich gebe dich Bescheid." },
    { word: "der Hund", meaning: "", sentence: "Der  Hund schläft." },
  ],
};
const REPLY = {
  results: [
    {
      number: 1,
      corrected: "Ich gebe dir Bescheid.",
      meaning_ok: true,
      natural_version: "Ich gebe dir Bescheid.",
      explanation: " „Bescheid geben“ đi với Dativ. ",
    },
    { number: 2, corrected: "Der Hund schläft.", meaning_ok: true, natural_version: "", explanation: "" },
  ],
};

class FakeStore implements Store {
  answer: CheckClaim = "claimed";
  finished: boolean[] = [];
  logs: CallLog[] = [];
  finishFails = false;
  userIdForToken(token: string) {
    return Promise.resolve(token === "good-token" ? USER : null);
  }
  claim() {
    return Promise.resolve(this.answer);
  }
  finish(_userId: string, _day: string, checked: boolean) {
    this.finished.push(checked);
    return this.finishFails ? Promise.reject(new Error("db")) : Promise.resolve();
  }
  logCall(log: CallLog) {
    this.logs.push(log);
    return Promise.resolve();
  }
}

async function run(store: FakeStore, replies: (string | Error)[], body: unknown = BODY, token = "good-token") {
  const calls: Parameters<CallModel>[] = [];
  const callModel: CallModel = (...args) => {
    calls.push(args);
    const next = replies.shift();
    if (next === undefined) throw new Error("no more scripted replies");
    if (next instanceof Error) return Promise.reject(next);
    return Promise.resolve<ModelReply>({ content: next, inputTokens: 10, outputTokens: 5 });
  };
  const response = await handleRequest(
    new Request("http://localhost/check-sentences", {
      method: "POST",
      headers: { Authorization: `Bearer ${token}` },
      body: JSON.stringify(body),
    }),
    { store, callModel, provider: "groq", model: "test-model" },
  );
  return { status: response.status, json: await response.json(), calls };
}

Deno.test("prompt.ts matches the prompt file", async () => {
  const file = await Deno.readTextFile(new URL("../../../prompts/sentences-v1.md", import.meta.url));
  assertEquals(SYSTEM_PROMPT, file);
});

Deno.test("a valid reply comes back with marks that follow from the texts", async () => {
  const store = new FakeStore();
  const { status, json, calls } = await run(store, [JSON.stringify(REPLY)]);
  assertEquals(status, 200);
  assertEquals(json, {
    status: "checked",
    results: [
      {
        corrected: "Ich gebe dir Bescheid.",
        spelling_ok: false,
        meaning_ok: true,
        // The same sentence again is no better version.
        natural_ok: true,
        natural_version: null,
        explanation: "„Bescheid geben“ đi với Dativ.",
      },
      {
        corrected: "Der Hund schläft.",
        // The double space is not a mistake.
        spelling_ok: true,
        meaning_ok: true,
        natural_ok: true,
        natural_version: null,
        explanation: "",
      },
    ],
  });
  assertEquals(store.finished, [true]);
  const system = calls[0][2][0].content;
  assert(system.includes("in Vietnamese,"));
  assert(system.includes("level B1"));
  assertFalse(system.includes("{{"));
  assertEquals(JSON.parse(calls[0][2][1].content).items[0].number, 1);
});

Deno.test("a bad reply is retried once and then gives the check back", async () => {
  const store = new FakeStore();
  const missing = JSON.stringify({ results: REPLY.results.slice(0, 1) });
  const { json } = await run(store, [missing, new ProviderError("HTTP 429")]);
  assertEquals(json, { status: "unavailable", reason: "invalid_response" });
  assertEquals(store.finished, [false]);
  assertEquals(store.logs.map((log) => log.validationResult), ["schema_mismatch", "provider_error"]);
});

Deno.test("results in the wrong order are not matched to the wrong sentence", async () => {
  const store = new FakeStore();
  const swapped = JSON.stringify({ results: [...REPLY.results].reverse() });
  const { json } = await run(store, [swapped, JSON.stringify(REPLY)]);
  assertEquals(json.status, "checked");
  assertEquals(store.logs.length, 2);
});

Deno.test("the daily limit stops the request before the model", async () => {
  const store = new FakeStore();
  store.answer = "used";
  const { json, calls } = await run(store, []);
  assertEquals(json, { status: "unavailable", reason: "daily_limit" });
  assertEquals(calls.length, 0);
  assertEquals(store.finished, []);
});

Deno.test("the learner gets the answer even when the claim can't be finished", async () => {
  const store = new FakeStore();
  store.finishFails = true;
  const { json } = await run(store, [JSON.stringify(REPLY)]);
  assertEquals(json.status, "checked");
});

Deno.test("logs never contain words or sentences", async () => {
  const store = new FakeStore();
  await run(store, ["{", JSON.stringify(REPLY)]);
  const logs = JSON.stringify(store.logs);
  assertFalse(logs.includes("Bescheid"));
  assertFalse(logs.includes("Hund"));
});

Deno.test("bad requests never reach the model", async () => {
  const item = BODY.items[0];
  const bad: unknown[] = [
    null,
    { ...BODY, day: "2026-02-31" },
    { ...BODY, day: "heute" },
    { ...BODY, language: "fr" },
    { ...BODY, language: "toString" },
    { ...BODY, level: "C2" },
    { ...BODY, items: [] },
    { ...BODY, items: Array(6).fill(item) },
    { ...BODY, items: [{ ...item, sentence: "  " }] },
    { ...BODY, items: [{ ...item, sentence: "a".repeat(MAX_LENGTH + 1) }] },
    { ...BODY, items: [{ word: "x", sentence: "y" }] },
  ];
  for (const body of bad) {
    const { status, calls } = await run(new FakeStore(), [], body);
    assertEquals(status, 400, JSON.stringify(body)?.slice(0, 80));
    assertEquals(calls.length, 0);
  }
  assertEquals((await run(new FakeStore(), [], BODY, "bad-token")).status, 401);
});
