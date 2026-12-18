// 애플 연결 끊기 서버 기능의 판단 부분 시험 (2026-12-18).
// 실행: node --test supabase/functions/revoke-apple-token/apple_test.ts
//
// 애플·Supabase 서버는 가짜 fetch 로 대신한다. 서명은 시험 안에서 새로 만든
// P-256 키로 하고, 그 짝 공개키로 맞는지 확인한다.
import { test } from "node:test";
import assert from "node:assert/strict";
import { makeClientSecret, revokeAppleToken } from "./apple.ts";
import type { AppleConfig, RevokeDeps } from "./apple.ts";

const SUPABASE = "https://proj.supabase.co";
const APPLE = "https://appleid.apple.com";

function b64(bytes: Uint8Array): string {
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s);
}
const b64url = (bytes: Uint8Array) =>
  b64(bytes).replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");
function fromB64url(s: string): Uint8Array {
  const t = s.replace(/-/g, "+").replace(/_/g, "/");
  const bin = atob(t + "=".repeat((4 - (t.length % 4)) % 4));
  return Uint8Array.from(bin, (c) => c.charCodeAt(0));
}
const jsonPart = (s: string) => JSON.parse(new TextDecoder().decode(fromB64url(s)));
/** 애플이 돌려주는 id_token 흉내. 서명은 보지 않으니 아무 값이면 된다. */
const fakeIdToken = (payload: object) =>
  `${b64url(new TextEncoder().encode('{"alg":"RS256"}'))}.${
    b64url(new TextEncoder().encode(JSON.stringify(payload)))
  }.sig`;

async function newKey() {
  const pair = await crypto.subtle.generateKey(
    { name: "ECDSA", namedCurve: "P-256" },
    true,
    ["sign", "verify"],
  );
  const der = new Uint8Array(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  const pem = `-----BEGIN PRIVATE KEY-----\n${
    b64(der).match(/.{1,64}/g)!.join("\n")
  }\n-----END PRIVATE KEY-----\n`;
  return { pem, publicKey: pair.publicKey };
}

async function config(): Promise<AppleConfig> {
  const { pem } = await newKey();
  return { teamId: "TEAM1", keyId: "KEY1", clientId: "com.example.app", privateKeyPem: pem };
}

interface Call {
  url: string;
  init: RequestInit;
}

/** 주소별로 답을 정해 두는 가짜 fetch. 부른 기록을 남긴다. */
function fakeFetch(routes: Record<string, () => Response>) {
  const calls: Call[] = [];
  const fn = async (input: RequestInfo | URL, init: RequestInit = {}) => {
    const url = String(input);
    calls.push({ url, init });
    const route = routes[url];
    if (!route) throw new Error(`예상 못 한 요청: ${url}`);
    return route();
  };
  return { fetch: fn as typeof fetch, calls };
}

const appleUser = (sub: string) =>
  Response.json({
    id: "user-1",
    identities: [{ provider: "apple", id: sub, identity_data: { sub } }],
  });

const tokenOk = (sub: string, extra: object = { refresh_token: "R1", access_token: "A1" }) =>
  Response.json({ ...extra, id_token: fakeIdToken({ sub }) });

async function deps(
  routes: Record<string, () => Response>,
  cfg: AppleConfig | null = null,
): Promise<{ deps: RevokeDeps; calls: Call[] }> {
  const f = fakeFetch(routes);
  return {
    deps: {
      fetch: f.fetch,
      supabaseUrl: SUPABASE,
      anonKey: "ANON",
      config: cfg ?? (await config()),
      now: () => 1_700_000_000,
    },
    calls: f.calls,
  };
}

const form = (c: Call) => new URLSearchParams(String(c.init.body));

test("애플에 보낼 서명 문서: 머리·내용이 애플 규칙대로고 서명이 맞는다", async () => {
  const { pem, publicKey } = await newKey();
  const jwt = await makeClientSecret(
    { teamId: "TEAM1", keyId: "KEY1", clientId: "com.example.app", privateKeyPem: pem },
    1_700_000_000,
  );
  const [h, p, s] = jwt.split(".");
  assert.deepEqual(jsonPart(h), { alg: "ES256", kid: "KEY1" });
  assert.deepEqual(jsonPart(p), {
    iss: "TEAM1",
    iat: 1_700_000_000,
    exp: 1_700_000_300,
    aud: APPLE,
    sub: "com.example.app",
  });
  const ok = await crypto.subtle.verify(
    { name: "ECDSA", hash: "SHA-256" },
    publicKey,
    fromB64url(s),
    new TextEncoder().encode(`${h}.${p}`),
  );
  assert.equal(ok, true);
});

test("키를 한 줄로(줄바꿈이 \\n 글자로) 넣어도 서명한다", async () => {
  const { pem, publicKey } = await newKey();
  const oneLine = pem.trim().replace(/\n/g, "\\n");
  const jwt = await makeClientSecret(
    { teamId: "T", keyId: "K", clientId: "c", privateKeyPem: oneLine },
    1,
  );
  const [h, p, s] = jwt.split(".");
  const ok = await crypto.subtle.verify(
    { name: "ECDSA", hash: "SHA-256" },
    publicKey,
    fromB64url(s),
    new TextEncoder().encode(`${h}.${p}`),
  );
  assert.equal(ok, true);
});

test("같은 애플 계정이면 코드를 토큰으로 바꿔 끊는다", async () => {
  const { deps: d, calls } = await deps({
    [`${SUPABASE}/auth/v1/user`]: () => appleUser("APPLE-SUB"),
    [`${APPLE}/auth/token`]: () => tokenOk("APPLE-SUB"),
    [`${APPLE}/auth/revoke`]: () => new Response(null, { status: 200 }),
  });
  const r = await revokeAppleToken("CODE-1", "USER-JWT", d);
  assert.deepEqual(r, { status: 200, body: { ok: true } });

  const [user, token, revoke] = calls;
  const h = user.init.headers as Record<string, string>;
  assert.equal(h.Authorization, "Bearer USER-JWT");
  assert.equal(h.apikey, "ANON");

  assert.equal(token.init.method, "POST");
  assert.equal(form(token).get("code"), "CODE-1");
  assert.equal(form(token).get("grant_type"), "authorization_code");
  assert.equal(form(token).get("client_id"), "com.example.app");
  assert.equal(form(token).get("client_secret")!.split(".").length, 3);

  assert.equal(revoke.url, `${APPLE}/auth/revoke`);
  assert.equal(form(revoke).get("token"), "R1");
  assert.equal(form(revoke).get("token_type_hint"), "refresh_token");
  assert.equal(form(revoke).get("client_id"), "com.example.app");
});

test("오래 쓰는 토큰이 없으면 짧은 토큰으로 끊는다", async () => {
  const { deps: d, calls } = await deps({
    [`${SUPABASE}/auth/v1/user`]: () => appleUser("S"),
    [`${APPLE}/auth/token`]: () => tokenOk("S", { access_token: "A1" }),
    [`${APPLE}/auth/revoke`]: () => new Response(null, { status: 200 }),
  });
  const r = await revokeAppleToken("CODE-1", "USER-JWT", d);
  assert.equal(r.body.ok, true);
  assert.equal(form(calls[2]).get("token"), "A1");
  assert.equal(form(calls[2]).get("token_type_hint"), "access_token");
});

test("다른 애플 계정의 코드면 아무것도 끊지 않는다", async () => {
  const { deps: d, calls } = await deps({
    [`${SUPABASE}/auth/v1/user`]: () => appleUser("MINE"),
    [`${APPLE}/auth/token`]: () => tokenOk("SOMEONE-ELSE"),
  });
  const r = await revokeAppleToken("CODE-1", "USER-JWT", d);
  assert.deepEqual(r, { status: 403, body: { ok: false, reason: "apple_account_mismatch" } });
  assert.equal(calls.some((c) => c.url.endsWith("/auth/revoke")), false);
});

test("애플로 가입한 계정이 아니면 애플에 묻지 않는다", async () => {
  const { deps: d, calls } = await deps({
    [`${SUPABASE}/auth/v1/user`]: () =>
      Response.json({ id: "u", identities: [{ provider: "email", id: "u" }] }),
  });
  const r = await revokeAppleToken("CODE-1", "USER-JWT", d);
  assert.deepEqual(r, { status: 400, body: { ok: false, reason: "not_apple_account" } });
  assert.equal(calls.length, 1);
});

test("애플이 코드를 거절하면 이유를 남기고 끊기는 하지 않는다", async () => {
  const { deps: d, calls } = await deps({
    [`${SUPABASE}/auth/v1/user`]: () => appleUser("S"),
    [`${APPLE}/auth/token`]: () => Response.json({ error: "invalid_grant" }, { status: 400 }),
  });
  const r = await revokeAppleToken("CODE-1", "USER-JWT", d);
  assert.deepEqual(r, {
    status: 502,
    body: { ok: false, reason: "apple_token_exchange_failed", detail: "invalid_grant" },
  });
  assert.equal(calls.length, 2);
});

test("애플이 끊기를 거절하면 실패로 알린다", async () => {
  const { deps: d } = await deps({
    [`${SUPABASE}/auth/v1/user`]: () => appleUser("S"),
    [`${APPLE}/auth/token`]: () => tokenOk("S"),
    [`${APPLE}/auth/revoke`]: () => Response.json({ error: "invalid_client" }, { status: 400 }),
  });
  const r = await revokeAppleToken("CODE-1", "USER-JWT", d);
  assert.deepEqual(r, {
    status: 502,
    body: { ok: false, reason: "apple_revoke_failed", detail: "invalid_client" },
  });
});

test("애플 키가 아직 등록되지 않았으면 아무 데도 묻지 않는다", async () => {
  const f = fakeFetch({});
  const r = await revokeAppleToken("CODE-1", "USER-JWT", {
    fetch: f.fetch,
    supabaseUrl: SUPABASE,
    anonKey: "ANON",
    config: null,
    now: () => 1,
  });
  assert.deepEqual(r, { status: 503, body: { ok: false, reason: "not_configured" } });
  assert.equal(f.calls.length, 0);
});

test("코드가 없으면 거절한다", async () => {
  const { deps: d, calls } = await deps({});
  for (const bad of [undefined, null, "", 42]) {
    const r = await revokeAppleToken(bad, "USER-JWT", d);
    assert.deepEqual(r, { status: 400, body: { ok: false, reason: "missing_code" } });
  }
  assert.equal(calls.length, 0);
});

test("로그인하지 않았거나 확인이 안 되면 거절한다", async () => {
  const none = await deps({});
  assert.deepEqual(await revokeAppleToken("CODE-1", null, none.deps), {
    status: 401,
    body: { ok: false, reason: "unauthorized" },
  });

  const bad = await deps({
    [`${SUPABASE}/auth/v1/user`]: () => Response.json({ msg: "bad jwt" }, { status: 401 }),
  });
  assert.deepEqual(await revokeAppleToken("CODE-1", "EXPIRED", bad.deps), {
    status: 401,
    body: { ok: false, reason: "unauthorized" },
  });
  assert.equal(bad.calls.length, 1);
});
