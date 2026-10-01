/**
 * The live worker, under Node's own test runner: `npm test`. No dependencies -- Node strips the
 * types and already has fetch, Request and Response. Vendors are never called: `fetch` is
 * replaced per test, so these run offline and cost nothing.
 *
 * What is pinned is what a device depends on: the config's shape (the app fails closed to rung 0
 * on anything it cannot decode), the kill switches, and the two proxies' contracts.
 */

import { test, beforeEach, afterEach } from "node:test";
import assert from "node:assert/strict";
import worker, { type Env } from "../src/index.ts";

const realFetch = globalThis.fetch;
let calls: Array<{ url: string; init?: RequestInit }> = [];

/** Replaces fetch with one canned upstream response, recording what was asked for. */
function upstream(status: number, body: unknown) {
  globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
    calls.push({ url: String(input), init });
    return new Response(typeof body === "string" ? body : JSON.stringify(body), { status });
  }) as typeof fetch;
}

beforeEach(() => {
  calls = [];
  globalThis.fetch = (async () => {
    throw new Error("a test reached the network");
  }) as typeof fetch;
});

afterEach(() => {
  globalThis.fetch = realFetch;
});

const call = (method: string, path: string, env: Env = {}, body?: unknown) =>
  worker.fetch(
    new Request(`https://quokka.test${path}`, {
      method,
      body: body === undefined ? undefined : typeof body === "string" ? body : JSON.stringify(body),
    }),
    env,
  );

// MARK: - Routing

test("unknown routes and wrong methods are a JSON 404", async () => {
  for (const [method, path] of [["GET", "/nope"], ["POST", "/config"], ["GET", "/transcript"]]) {
    const response = await call(method, path);
    assert.equal(response.status, 404, `${method} ${path}`);
    assert.deepEqual(await response.json(), { error: "no such endpoint" });
  }
});

// MARK: - /config

test("config without a provider key never advertises rung 3", async () => {
  const config = await (await call("GET", "/config")).json();
  assert.ok(!config.enabledRungs.includes("hosted"));
  assert.ok(config.enabledRungs.includes("sharedFile"));
});

test("config is cached briefly so a switch thrown here reaches devices fast", async () => {
  const response = await call("GET", "/config");
  assert.equal(response.headers.get("cache-control"), "public, max-age=900");
  assert.match(response.headers.get("content-type") ?? "", /application\/json/);
});

test("config decodes the way the app's ResolverConfig does", async () => {
  const config = await (await call("GET", "/config")).json();
  // Mirrors ios/QuokkaDesign/Sources/QuokkaEngine: Platform, TranscriptRung, ResolverRule.Strategy.
  const platforms = ["youtube", "reddit", "tiktok", "instagram", "pinterest", "x", "threads", "vimeo", "cosmos", "web"];
  const rungs = ["sharedFile", "resolveOnDevice", "hosted"];

  assert.equal(typeof config.version, "number");
  assert.ok(Number.isInteger(config.version) && config.version >= 1);
  for (const rung of config.enabledRungs) assert.ok(rungs.includes(rung), `unknown rung ${rung}`);

  for (const rule of config.rules) {
    assert.ok(platforms.includes(rule.platform), `unknown platform ${rule.platform}`);
    assert.ok(["htmlPattern", "webView"].includes(rule.strategy), `unknown strategy ${rule.strategy}`);
    assert.equal(typeof rule.requestTemplate, "string");
    assert.ok(/\{(id|url|rawurl)\}/.test(rule.requestTemplate), `${rule.platform} template fills nothing`);
    if (rule.strategy === "webView") {
      assert.equal(typeof rule.script, "string", `${rule.platform} webView rule has no script`);
    } else {
      assert.ok(rule.mediaPatterns?.length > 0, `${rule.platform} htmlPattern rule has no patterns`);
      for (const pattern of rule.mediaPatterns) new RegExp(pattern); // throws on a broken pattern
    }
    if (rule.maxBytes !== undefined) assert.ok(rule.maxBytes > 0 && rule.maxBytes <= 500_000_000);
  }
  const named = config.rules.map((r: { platform: string }) => r.platform);
  assert.equal(new Set(named).size, named.length, "one rule per platform -- the app takes the first");
});

test("config switches no account connection on until a platform approves the app", async () => {
  const config = await (await call("GET", "/config")).json();
  assert.ok(config.connections === undefined || config.connections.length === 0);
});

test("the webView script returns only http(s) media, never a blob: handle", async () => {
  const config = await (await call("GET", "/config")).json();
  const script = config.rules.find((r: { strategy: string }) => r.strategy === "webView").script as string;
  const run = (videos: Array<{ currentSrc?: string; src?: string; sources?: string[] }>) => {
    const document = {
      querySelectorAll: () =>
        videos.map((v) => ({
          currentSrc: v.currentSrc ?? "",
          src: v.src ?? "",
          querySelectorAll: () => (v.sources ?? []).map((src) => ({ src })),
        })),
    };
    return new Function("document", `return ${script}`)(document);
  };
  assert.equal(run([]), null);
  assert.equal(run([{ currentSrc: "blob:https://www.tiktok.com/abc" }]), null);
  assert.equal(run([{ currentSrc: "blob:x", src: "https://cdn.example/v.mp4" }]), "https://cdn.example/v.mp4");
  assert.equal(run([{ sources: ["blob:x", "https://cdn.example/s.mp4"] }]), "https://cdn.example/s.mp4");
});

test("the reddit patterns find a fallback_url in escaped and plain markup", async () => {
  const config = await (await call("GET", "/config")).json();
  const reddit = config.rules.find((r: { platform: string }) => r.platform === "reddit");
  const body = `{"fallback_url": "https://v.redd.it/abc/DASH_720.mp4?source=fallback"}`;
  const hit = reddit.mediaPatterns.map((p: string) => new RegExp(p).exec(body)?.[1]).find(Boolean);
  assert.equal(hit, "https://v.redd.it/abc/DASH_720.mp4?source=fallback");
});

// MARK: - /transcript (rung 3)

test("rung 3 refuses without a provider key, before reading the body", async () => {
  const response = await call("POST", "/transcript", {}, { url: "https://x" });
  assert.equal(response.status, 503);
  assert.equal(calls.length, 0);
});

test("rung 3 rejects a body that is not JSON or has no url", async () => {
  const env = { TRANSCRIPT_API_KEY: "k" };
  assert.equal((await call("POST", "/transcript", env, "not json")).status, 400);
  assert.equal((await call("POST", "/transcript", env, {})).status, 400);
});

test("rung 3 converts the provider's milliseconds to seconds and joins the text", async () => {
  upstream(200, {
    lang: "en",
    content: [
      { text: "Stop filming like this.", offset: 0, duration: 1800 },
      { text: "Face the window.", offset: 1800, duration: 1200 },
    ],
  });
  const response = await call("POST", "/transcript", { TRANSCRIPT_API_KEY: "k" }, { url: "https://www.tiktok.com/@a/video/1", lang: "en" });
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), {
    text: "Stop filming like this. Face the window.",
    lang: "en",
    segments: [
      { text: "Stop filming like this.", start: 0, duration: 1.8 },
      { text: "Face the window.", start: 1.8, duration: 1.2 },
    ],
  });

  const sent = new URL(calls[0].url);
  assert.equal(sent.searchParams.get("url"), "https://www.tiktok.com/@a/video/1");
  assert.equal(sent.searchParams.get("lang"), "en");
  assert.equal((calls[0].init?.headers as Record<string, string>)["x-api-key"], "k");
});

test("rung 3 takes plain-text content with no segments", async () => {
  upstream(200, { content: "  just words  " });
  const body = await (await call("POST", "/transcript", { TRANSCRIPT_API_KEY: "k" }, { url: "https://x" })).json();
  assert.deepEqual(body, { text: "just words", lang: null, segments: [] });
});

test("rung 3 turns a queued job into a retryable 503 and passes refusals through", async () => {
  upstream(202, {});
  assert.equal((await call("POST", "/transcript", { TRANSCRIPT_API_KEY: "k" }, { url: "https://x" })).status, 503);
  upstream(404, {});
  assert.equal((await call("POST", "/transcript", { TRANSCRIPT_API_KEY: "k" }, { url: "https://x" })).status, 404);
});

// MARK: - /extract

test("extract refuses without a key, and refuses an empty transcript", async () => {
  assert.equal((await call("POST", "/extract", {}, { transcript: "hi" })).status, 503);
  assert.equal((await call("POST", "/extract", { ANTHROPIC_API_KEY: "k" }, { transcript: "   " })).status, 400);
  assert.equal(calls.length, 0);
});

test("extract returns the model's title and hook, and caps what it sends", async () => {
  upstream(200, { content: [{ text: '{"title":"Window light","hook":"Stop filming like this."}' }] });
  const long = "word ".repeat(5000);
  const response = await call("POST", "/extract", { ANTHROPIC_API_KEY: "k" }, { transcript: long });
  assert.deepEqual(await response.json(), { title: "Window light", hook: "Stop filming like this." });

  const sent = JSON.parse(String(calls[0].init?.body));
  assert.equal(sent.model, "claude-haiku-4-5-20251001");
  assert.ok(sent.messages[0].content.length <= 12000);
});

test("extract reports a non-JSON answer as a failure rather than salvaging it", async () => {
  upstream(200, { content: [{ text: "Sure! The title is Window light." }] });
  const response = await call("POST", "/extract", { ANTHROPIC_API_KEY: "k" }, { transcript: "Stop." });
  assert.equal(response.status, 502);
});
