// 애플로 가입한 사람이 탈퇴할 때 애플 쪽 연결을 끊는 서버 기능 (2026-12-18).
// 판단은 apple.ts 에 있다. 여기서는 요청을 받아 넘기고 답만 돌려준다.
// 앱은 탈퇴 중에 이 기능을 부르고, 실패해도 탈퇴는 그대로 마친다.
//
// 필요한 비밀값 — 사용자가 직접 넣는다. 코드에 적지 않는다:
//   APPLE_KEY_ID       애플 개발자 사이트에서 만든 '애플 로그인' 키의 번호
//   APPLE_PRIVATE_KEY  그 키 파일(.p8) 내용
// 바꿀 일이 없으면 비워 둔다: APPLE_TEAM_ID(기본 DGQB2M7XR6),
//                            APPLE_CLIENT_ID(기본 앱 번들 com.glution.nakstar)
import { revokeAppleToken } from "./apple.ts";

Deno.serve(async (req) => {
  try {
    let code: unknown = null;
    try {
      code = (await req.json())?.code;
    } catch {
      // 본문이 없거나 JSON 이 아니다 → 아래에서 missing_code 로 답한다
    }
    const auth = req.headers.get("Authorization") ?? "";
    const userJwt = auth.startsWith("Bearer ") ? auth.slice("Bearer ".length) : null;

    const keyId = Deno.env.get("APPLE_KEY_ID");
    const privateKeyPem = Deno.env.get("APPLE_PRIVATE_KEY");
    const result = await revokeAppleToken(code, userJwt, {
      fetch,
      supabaseUrl: Deno.env.get("SUPABASE_URL")!,
      anonKey: Deno.env.get("SUPABASE_ANON_KEY")!,
      config: keyId && privateKeyPem
        ? {
          keyId,
          privateKeyPem,
          teamId: Deno.env.get("APPLE_TEAM_ID") || "DGQB2M7XR6",
          clientId: Deno.env.get("APPLE_CLIENT_ID") || "com.glution.nakstar",
        }
        : null,
      now: () => Math.floor(Date.now() / 1000),
    });
    // 실패 이유만 남긴다 — 코드·토큰·키는 절대 기록하지 않는다.
    if (!result.body.ok) {
      console.error(
        `revoke-apple-token: ${result.body.reason}${
          result.body.detail ? ` (${result.body.detail})` : ""
        }`,
      );
    }
    return Response.json(result.body, { status: result.status });
  } catch (e) {
    const what = e instanceof Error ? `${e.name}: ${e.message}` : "unknown";
    console.error(`revoke-apple-token: internal ${what}`);
    return Response.json({ ok: false, reason: "internal" }, { status: 500 });
  }
});
