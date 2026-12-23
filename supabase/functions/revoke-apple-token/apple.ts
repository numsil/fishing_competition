// 애플로 가입한 사람이 탈퇴할 때 애플 쪽 연결을 끊는다 (2026-12-18).
//
// 애플 심사 기준 5.1.1(v): 애플 로그인을 쓰는 앱은 탈퇴 때 애플 서버에 요청해
// 연결(토큰)을 끊어야 한다. 앱이 탈퇴 직전에 애플 확인 창에서 받은 일회용
// 코드를 보내오면:
//   1) 부른 사람이 누구인지, 그 계정에 붙은 애플 연결 번호를 확인하고
//   2) 코드를 애플 토큰으로 바꾼 뒤 같은 애플 계정인지 맞춰 보고
//   3) 애플에 그 토큰을 끊어 달라고 요청한다.
//
// 판단은 전부 여기에 두고 index.ts 는 껍데기만 둔다 — deno 전용 기능을 쓰지
// 않아서 노드로 시험할 수 있다 (apple_test.ts).

const APPLE = "https://appleid.apple.com";

export interface AppleConfig {
  teamId: string;
  keyId: string;
  clientId: string;
  privateKeyPem: string;
}

export interface RevokeDeps {
  fetch: typeof fetch;
  supabaseUrl: string;
  anonKey: string;
  /** null 이면 애플 키가 아직 등록되지 않은 것. */
  config: AppleConfig | null;
  /** 지금 시각(초). */
  now: () => number;
}

export interface RevokeResult {
  status: number;
  body: { ok: boolean; reason?: string; detail?: string };
}

const fail = (status: number, reason: string, detail?: string): RevokeResult => ({
  status,
  body: detail ? { ok: false, reason, detail } : { ok: false, reason },
});

function b64url(bytes: Uint8Array): string {
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");
}

const b64urlJson = (o: unknown) => b64url(new TextEncoder().encode(JSON.stringify(o)));

function pemToDer(pem: string): ArrayBuffer {
  const body = pem
    // 대시보드에 한 줄로 붙여 넣으면 줄바꿈이 \n 두 글자로 들어온다
    .replace(/\\n/g, "\n")
    .replace(/-----[^-]+-----/g, "")
    .replace(/\s/g, "");
  return Uint8Array.from(atob(body), (c) => c.charCodeAt(0)).buffer;
}

/** 애플에 보낼 서명 문서(클라이언트 시크릿). 5분만 쓴다. */
export async function makeClientSecret(cfg: AppleConfig, nowSec: number): Promise<string> {
  const unsigned = `${b64urlJson({ alg: "ES256", kid: cfg.keyId })}.${
    b64urlJson({ iss: cfg.teamId, iat: nowSec, exp: nowSec + 300, aud: APPLE, sub: cfg.clientId })
  }`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(cfg.privateKeyPem),
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"],
  );
  // 웹 암호 기능의 ECDSA 서명은 r||s 64바이트 — ES256 이 원하는 모양 그대로다.
  const sig = await crypto.subtle.sign(
    { name: "ECDSA", hash: "SHA-256" },
    key,
    new TextEncoder().encode(unsigned),
  );
  return `${unsigned}.${b64url(new Uint8Array(sig))}`;
}

/** JWT 가운데(내용)를 읽는다. 서명은 보지 않는다 — 애플에서 방금 직접 받은 것만 넣는다. */
export function jwtPayload(token: string): Record<string, unknown> | null {
  const part = token.split(".")[1];
  if (!part) return null;
  try {
    const t = part.replace(/-/g, "+").replace(/_/g, "/");
    const bin = atob(t + "=".repeat((4 - (t.length % 4)) % 4));
    const v = JSON.parse(new TextDecoder().decode(Uint8Array.from(bin, (c) => c.charCodeAt(0))));
    return v && typeof v === "object" ? v as Record<string, unknown> : null;
  } catch {
    return null;
  }
}

/** 이 계정에 붙은 애플 연결 번호(애플 sub). 없으면 null. */
export function appleSubOf(user: unknown): string | null {
  // deno-lint-ignore no-explicit-any
  const ids = (user as any)?.identities;
  if (!Array.isArray(ids)) return null;
  for (const i of ids) {
    if (i?.provider !== "apple") continue;
    const sub = i?.identity_data?.sub ?? i?.id;
    if (typeof sub === "string" && sub.length > 0) return sub;
  }
  return null;
}

function form(fields: Record<string, string>): RequestInit {
  return {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams(fields).toString(),
  };
}

/** 애플 오류 답의 이유 칸(invalid_grant 같은 것). 비밀이 아니라 기록에 남겨도 된다. */
async function appleError(res: Response): Promise<string | undefined> {
  try {
    const e = (await res.json())?.error;
    return typeof e === "string" ? e : undefined;
  } catch {
    return undefined;
  }
}

export async function revokeAppleToken(
  code: unknown,
  userJwt: string | null,
  deps: RevokeDeps,
): Promise<RevokeResult> {
  const cfg = deps.config;
  if (!cfg) return fail(503, "not_configured");
  if (typeof code !== "string" || code.length === 0) return fail(400, "missing_code");
  if (!userJwt) return fail(401, "unauthorized");

  // 1) 부른 사람과 그 계정의 애플 연결 번호
  const userRes = await deps.fetch(`${deps.supabaseUrl}/auth/v1/user`, {
    headers: { apikey: deps.anonKey, Authorization: `Bearer ${userJwt}` },
  });
  if (!userRes.ok) return fail(401, "unauthorized");
  const expectedSub = appleSubOf(await userRes.json());
  if (!expectedSub) return fail(400, "not_apple_account");

  // 2) 일회용 코드 → 애플 토큰. 같은 애플 계정인지 맞춰 본다 — 다르면
  //    남의(또는 다른) 애플 계정 연결을 끊게 되니 아무것도 하지 않는다.
  const clientSecret = await makeClientSecret(cfg, deps.now());
  const tokenRes = await deps.fetch(
    `${APPLE}/auth/token`,
    form({
      client_id: cfg.clientId,
      client_secret: clientSecret,
      code,
      grant_type: "authorization_code",
    }),
  );
  if (!tokenRes.ok) {
    return fail(502, "apple_token_exchange_failed", await appleError(tokenRes));
  }
  const tokens = await tokenRes.json() as {
    refresh_token?: string;
    access_token?: string;
    id_token?: string;
  };
  if (jwtPayload(tokens.id_token ?? "")?.sub !== expectedSub) {
    return fail(403, "apple_account_mismatch");
  }

  // 3) 끊기. 오래 쓰는 토큰(refresh)을 끊으면 이 앱과의 연결이 통째로 풀린다.
  const token = tokens.refresh_token ?? tokens.access_token;
  if (!token) return fail(502, "apple_no_token");
  const revokeRes = await deps.fetch(
    `${APPLE}/auth/revoke`,
    form({
      client_id: cfg.clientId,
      client_secret: clientSecret,
      token,
      token_type_hint: tokens.refresh_token ? "refresh_token" : "access_token",
    }),
  );
  if (!revokeRes.ok) return fail(502, "apple_revoke_failed", await appleError(revokeRes));
  return { status: 200, body: { ok: true } };
}
