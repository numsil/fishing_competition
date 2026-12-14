# 오프라인 조과 촬영·업로드 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 조과 사진은 낚스타 카메라로만 찍는다. 찍은 사진은 폰 안 보관함에 먼저 넣고, 인터넷이 되면 앱이 알아서 올린다. 촬영 시각은 서버가 확인한다. 앱 밖으로 나가는 사진에는 슬림 B 워터마크를 붙인다.

**Architecture:**
- **서버:** `posts` 에 촬영 칼럼 3개와 RPC `submit_catch` 하나를 더한다. 이 RPC 는 검사, 글 저장, 개인 기록 인증 요청을 한 트랜잭션에서 하고, 같은 촬영 ID 는 한 번만 받는다.
- **앱:** `lib/features/catch_box/` 에 세 가지를 둔다.
  - 보관함: 앱 전용 폴더에 사진과 항목별 JSON 을 저장한다.
  - 업로더: 한 장씩 올리고, 서버가 받았다고 답한 뒤에만 폰에서 지운다.
  - 촬영 흐름
- **입력 화면:** 기존 화면을 바꿔, 보관함 항목에 입력값을 채워 대기열에 넣게 한다.
- **워터마크:** `lib/core/watermark/` 에서 Canvas 로 그린다. 사진 저장 버튼과 업로드 후 갤러리 사본에만 쓴다.

**Tech Stack:** Flutter (Dart ^3.8.1), Riverpod 2 + riverpod_generator, freezed / json_serializable, go_router, supabase_flutter (plpgsql RPC·트리거), image_picker, flutter_image_compress, gal, flutter_svg, flutter_local_notifications 22 + timezone, shared_preferences, 네이티브 MethodChannel (Kotlin, Swift)

**Spec:** `docs/superpowers/specs/2026-12-14-offline-catch-capture-design.md`

## Global Constraints

- 구조는 UI → Provider → Repository → Supabase 다. 화면과 프로바이더는 Supabase 를 직접 부르지 않는다. 보관함 파일과 폰 설정도 data 계층 클래스로만 읽고 쓴다.
- Supabase 조회는 필요한 칼럼만 고른다. `select('*')` 는 쓰지 않는다.
- UI 는 공통 위젯과 토큰만 쓴다.
  - 공통 위젯: AppButton, AppIconButton, AppTextField, AppCard, AppListRow, EmptyState, AppSnackBar, AppTappable, AppAppBar
  - 토큰: AppColors, AppSpacing, AppTextStyles, AppRadius, AppIconSize
  - `Color(0x…)` 는 쓰지 않는다. 아이콘은 lucide_icons 를 쓴다.
  - `flutter test test/core/design_system_guard_test.dart` 가 통과해야 한다.
- `lib/core/widgets/` 에 새 공통 위젯을 만들지 않는다. 화면 전용 위젯은 그 기능 폴더에 둔다. 공통 위젯이 꼭 필요해지면 사용자에게 먼저 묻는다.
- 마이그레이션 절차:
  - 파일은 `/Users/jun/.local/bin/supabase migration new <이름>` 으로 만든다. 파일 안에는 BEGIN/COMMIT 을 쓰지 않는다.
  - prod 에 적용하기 전에 `begin … rollback` 으로 드라이런한다. 적용은 psql 로 한다.
  - `<prod>` 는 CLAUDE.md 의 접속 문자열이다: `postgresql://postgres.zpcmpfrswlbnqkqrmvxu@aws-1-ap-south-1.pooler.supabase.com:5432/postgres`
  - DB 비밀번호는 사용자가 직접 입력한다. 파일이나 문서에 남기지 않는다.
  - SQL Editor 로 DDL 을 실행하지 않는다. `supabase db push/pull` 도 쓰지 않는다. `supabase_old/` 는 건드리지 않는다.
- 새 패키지는 `shared_preferences: ^2.5.3` 와 `timezone: ^0.11.2` 둘뿐이다. 둘 다 이미 pubspec.lock 에 간접 의존으로 들어 있다. 인터넷 연결 감지 패키지는 넣지 않는다.
- 촬영 시각 확인의 허용 오차는 **2분(120000ms)** 이다.
- 조과 사진은 긴 변 1280 으로 줄여 올린다(`compressForUpload(maxDimension: 1280)`). 저장 경로는 `post_images` 버킷의 `posts/{user_id}_{촬영ID}.jpg` 다.
- 문구는 아래 그대로 쓴다.
  - 리그 종료 알림 본문: `올리지 못한 조과 {N}건이 있어요. 1시간 안에 인터넷 되는 곳에서 낚스타를 열어주세요`
  - 처음 안내: `길게 누르면 바로 촬영`
  - 보관함 안내: `앱을 지우면 올리지 않은 사진도 지워져요`
  - 마감 거절: `리그 마감이 지났어요`, 버튼 `개인 기록으로 남기기`
  - 저장됨 시트: `📷 {대상} 보관함에 저장됨`, 버튼 `바꾸기` · `한 장 더` · `길이 입력`(무게 리그는 `무게 입력`) · `완료`
  - 워터마크: `✓ 낚스타 인증` · `nakstar.app` · `개인 기록`
  - 구버전 차단: `새 버전으로 업데이트해야 조과를 올릴 수 있어요.`
- freezed·riverpod 파일을 바꾸면 `dart run build_runner build --delete-conflicting-outputs` 로 생성 파일을 다시 만든다.
- 각 태스크 끝에 `flutter analyze` 를 돌려 새 경고가 없는지 확인한다.
- 커밋, push, flutter build/install 은 사용자가 요청할 때만 한다. 각 태스크의 "커밋" 단계도 사용자가 허락했을 때만 실행한다. push 는 develop 으로 한다.

## Review Focus

1. **업로드 도중 앱이 꺼진다.** `uploading` 으로 남은 항목은 다음 실행에서 다시 올라가야 하고, 글은 한 건만 생겨야 한다.
   - 테스트: Task 7 '중간에 꺼져 uploading 으로 남은 항목도 다음 실행에서 보낸다', Task 1 시나리오 2.
2. **종료 시각은 지났지만 아직 종료 처리 전인 리그에 올린다**(종료 처리는 최대 1시간 늦다). 종료 전에 찍은 사진은 승인되고, 종료 후에 찍은 사진은 거절돼야 한다.
   - 테스트: Task 1 시나리오 3, 4.
3. **한 폰에서 계정을 바꾼다.** 다른 계정의 보관함이 보이면 안 되고, 그 사진이 지금 계정 이름으로 올라가도 안 된다.
   - 테스트: Task 4 'list: 그 계정 것만…', Task 7 '다른 계정 항목은 보내지 않는다'.
4. **iOS 앱 업데이트로 앱 폴더 경로가 바뀐다.** 보관함 사진을 계속 찾을 수 있어야 한다. 그래서 파일 이름만 저장한다.
   - 테스트: Task 4 '저장 경로가 바뀌어도 사진을 찾는다'.
5. **스톱워치를 읽지 못하는 순간이 있다**(채널 오류). 사진은 그대로 보관함에 들어가고, 올릴 때 '확인 안 됨'으로 처리돼야 한다.
   - 테스트: Task 3 'CaptureStamp.take 는 스톱워치를 못 읽어도…', Task 7 '스톱워치를 못 읽으면…', Task 1 시나리오 6.

## 계획에서 정한 것 (스펙 §11 에서 맡긴 것과 조사하며 정한 것)

1. **다시 시도할 때 사진을 덮어쓰지 않는다.** `post_images` 버킷에는 UPDATE 정책이 없어서 upsert 가 실패한다(라이브 정책을 조회해 확인했다). 그래서 같은 경로에 사진이 이미 있으면(409) 이미 올라간 것으로 본다. 정책은 넓히지 않는다.
2. **시작 전 리그에 찍은 조과는 거절하지 않는다.** '모집 중' 리그로 찍은 조과는 기다렸다가 다시 보낸다(`not_started`). 오프라인 입구가 리그 시간 안의 '모집 중' 리그도 보여 주기 때문이다. 리그가 완료되거나 취소되면 그때 거절한다.
3. **촬영 칼럼과 촬영 글을 잠근다.** 작성자는 촬영 칼럼을 바꿀 수 없다. 낚스타로 찍은 글은 사진, 리그, 길이, 무게도 바꿀 수 없다. 지금은 작성자가 `review_status` 말고는 다 바꿀 수 있어서, 잠그지 않으면 인증 표시를 꾸밀 수 있다. 앱에는 원래 조과 글 편집 화면이 없어서(`post_card.dart:158` canEdit) 기존 기능에는 영향이 없다.
4. **입력 완료는 입력 화면에서 "등록"을 누른 것이다.** 입력 규칙은 지금 그대로다.
   - 리그: 길이 필수. 무게 리그는 g 필수.
   - 개인 기록 한 장: 길이 없이도 등록할 수 있다.
   - 개인 기록 일괄: 길이를 적은 사진만 등록한다.
5. **모든 촬영 버튼은 같은 흐름을 쓴다.** 대상은 가운데 버튼 길게 누르기, 리그 상세, 내 기록, 보관함의 촬영 버튼이다.
   - 흐름: 찍기 → "보관함에 저장됨" 시트(바꾸기 / 한 장 더 / 길이 입력 / 완료)
   - 입력 화면의 "사진 다시 찍기"는 없앤다. 다시 찍으려면 지우고 새로 찍는다.
6. **여러 장을 찍고 "길이 입력"을 누르면:**
   - 리그: 입력 화면이 한 장씩 차례로 열린다.
   - 개인 기록: 지금의 일괄 입력 화면이 열린다.
7. **올리는 때:** 앱 시작, 앱으로 돌아올 때, 등록 직후, 버튼을 누를 때. 실패하면 30초 → 1분 → 2분 → 5분 → 10분 간격으로 다시 시도한다. 이 재시도 타이머는 앱이 켜져 있는 동안만 돈다.
8. **저장 방식:**
   - 설정, 플래그, 내 리그 캐시: shared_preferences
   - 보관함 항목: 사진 옆 JSON 파일. 항목마다 따로 쓰므로 하나가 깨져도 나머지는 남는다.
9. **리그 종료 알림:**
   - 리그마다 하나씩, 종료 시각에 예약한다.
   - 안드로이드 정확 알람 권한 없이(inexact) 예약하므로 몇 분 늦게 뜰 수 있다.
   - UTC 로 예약한다. 절대 시각이라 지역 시간대가 필요 없다.
10. **갤러리 사본 설정 스위치는 보관함 화면 맨 위에 둔다.** 프로필의 설정 시트는 메뉴 목록이라 스위치를 넣을 자리가 없다.
11. **워터마크:**
    - 시안의 비율을 그대로 쓴다.
    - 숫자는 Bold 로 그린다. 앱에 있는 Pretendard 는 700 이 가장 굵다.
    - JPEG 품질은 92 다.
    - 색은 토큰만 쓴다: accent, onAccent, textPrimary, bg.
12. **심사 탭 정렬은 지금처럼 등록 순(최신이 위)이다.** 스펙 §11 은 촬영 순을 권했다. 하지만 오프라인에서 몇 시간 전에 찍은 사진이 한꺼번에 올라오면, 촬영 순 정렬에서는 그 사진들이 목록 아래에 묻혀 호스트가 놓친다. 대신 각 줄에 촬영 시각을 보여 준다.
13. **리그를 만들거나 고치면 항상 `allow_gallery=false` 로 저장한다.** 그러면 구버전 참가자 화면에서도 앨범 버튼이 사라진다. 구버전 앱이 읽는 칼럼이라 칼럼 자체는 남긴다.
14. **위치 동의는 폰에도 적어 둔다.** 동의는 서버에 기록돼 있어서 오프라인에서는 확인할 수 없다.
    - 온라인에서 동의가 확인되면 폰에도 적어 둔다.
    - 촬영 순간에는 그 기록이 있고 위치 권한도 이미 받았을 때만 좌표를 잡는다. 동의나 권한을 묻지 않는다.
15. **'내 조과 앨범' 묶음 공유에서 '리그 태그'를 없앤다.** 스펙에 없던 것이었고, 사용자가 필요 없다고 확인했다(2026-12-14). 묶음 공유 자체는 남기고, 항상 일반 피드로 올린다.
    - 지금 이 기능은 길이·무게를 손으로 적어 리그 글을 만든다. 그 글은 바로 승인되어 리그 순위에 들어간다(`album_bundle_share_screen.dart:80` → `feed_repository.dart:346`. `get_league_ranking` 은 리그의 승인된 글을 모두 센다). 카메라 전용 규칙과 촬영 시각 확인을 모두 비켜 가는 길이다.
    - prod 에서 이 기능으로 만든 리그 글은 0건이다. 다른 글의 사진을 다시 쓴 리그 글이 0건이었다.
    - 스펙 §8 의 구버전 차단(Task 15)은 리그 글의 직접 INSERT 를 모두 막는다. 그래서 태그를 남겨 두면 새 버전에서도 "업데이트해야" 오류가 난다.
    - 따라서 새 버전의 묶음 공유는 항상 일반 피드로 보낸다(`leagueId: null`). Task 15 를 켜면 이 길은 서버에서도 닫힌다.

## 파일 구조

| 파일 | 책임 |
|---|---|
| `supabase/migrations/*_offline_catch_capture.sql` | 촬영 칼럼, `submit_catch`, 트리거 보강 |
| `supabase/migrations/*_block_legacy_catch_insert.sql` | 출시 마지막 단계: 구버전 직접 등록 차단 |
| `supabase/tests/*.sql` | prod 에서 `begin…rollback` 으로 도는 시나리오 검증 |
| `lib/core/services/capture_clock.dart` | 스톱워치 채널, 촬영 도장(`CaptureStamp`) |
| `lib/core/services/catch_camera_service.dart` | 촬영, 안드로이드 복구. 결과에 도장을 붙인다 |
| `lib/core/utils/placemark_text.dart` | 좌표 → 주소 글자 |
| `lib/core/watermark/watermark_spec.dart` | 워터마크 내용·크기 규칙 (순수 함수) |
| `lib/core/watermark/catch_watermark.dart` | Canvas 로 그리기, JPEG 인코딩 |
| `lib/features/catch_box/data/capture_target.dart` | 찍은 사진이 들어갈 곳(리그/개인) |
| `lib/features/catch_box/data/catch_box_item.dart` | 보관함 항목 모델 |
| `lib/features/catch_box/data/catch_box_store.dart` | 앱 전용 폴더의 사진과 JSON 읽기·쓰기 |
| `lib/features/catch_box/data/my_league_cache.dart` | 내 리그 캐시, 촬영 후보 고르기 |
| `lib/features/catch_box/data/catch_submit_repository.dart` | 사진 올리기, `submit_catch` 호출 (Supabase) |
| `lib/features/catch_box/data/catch_box_uploader.dart` | 업로드 순서, 재시도, 삭제 시점 |
| `lib/features/catch_box/data/catch_box_providers.dart` | Riverpod 연결 |
| `lib/features/catch_box/data/capture_location.dart` | 촬영 순간 좌표 (묻지 않음) |
| `lib/features/catch_box/data/league_end_reminder.dart` | 리그 종료 알림 계산·예약 |
| `lib/features/catch_box/data/gallery_copy.dart` | 갤러리 사본 설정과 저장 |
| `lib/features/catch_box/presentation/capture_flow.dart` | 촬영 흐름, 입력 화면 열기 |
| `lib/features/catch_box/presentation/capture_saved_sheet.dart` | "보관함에 저장됨" 시트 |
| `lib/features/catch_box/presentation/capture_target_sheet.dart` | 대상 고르기 시트 |
| `lib/features/catch_box/presentation/catch_box_screen.dart` | 보관함 화면 |
| `lib/core/presentation/widgets/long_press_hint.dart` | 가운데 버튼 위 처음 안내 (MainScreen 전용) |

---

### Task 1: 서버 — 촬영 칼럼, `submit_catch`, 트리거 보강

**Files:**
- Create: `supabase/migrations/<타임스탬프>_offline_catch_capture.sql` (`/Users/jun/.local/bin/supabase migration new offline_catch_capture`)
- Create: `supabase/tests/offline_catch_capture_test.sql`

**Interfaces:**
- Produces (DB):
  - 칼럼: `posts.capture_id uuid`, `posts.captured_at timestamptz`, `posts.capture_verified boolean`. 모두 null 을 허용하고, 예전 글은 null 이다.
  - 유일 인덱스: `posts_capture_id_unique ON public.posts (capture_id) WHERE capture_id IS NOT NULL`
  - 함수: `public.submit_catch(p_capture_id uuid, p_league_id uuid, p_image_url text, p_image_hash text, p_aspect_ratio double precision, p_length numeric, p_weight numeric, p_caption text, p_location text, p_lat numeric, p_lng numeric, p_mono_elapsed_ms bigint, p_wall_elapsed_ms bigint, p_device_captured_at timestamptz) RETURNS jsonb`
    - SECURITY DEFINER, `SET search_path = public`
    - 권한: `REVOKE ALL … FROM PUBLIC, anon; GRANT EXECUTE … TO authenticated`
  - 받았을 때 반환값: `{"result":"created"|"exists","post_id":uuid,"review_status":"approved"|"held"|"pending","capture_verified":bool,"captured_at":timestamptz}`
  - 거절했을 때 반환값: `{"result":"rejected","reason":"not_participant"|"not_started"|"league_closed"|"outside_window"|"duplicate_photo"|"invalid_input"}`

- [ ] **Step 1: 실패하는 테스트를 쓴다** — `supabase/tests/offline_catch_capture_test.sql`

```sql
-- 오프라인 조과(submit_catch·촬영 칼럼 트리거) 검증. 반드시 begin … rollback 안에서 돌린다.
--   PGPASSWORD='<사용자 입력>' psql "<prod>" -v ON_ERROR_STOP=1 \
--     -c 'begin' -f supabase/tests/offline_catch_capture_test.sql -c 'rollback'
-- 실패하면 'FAIL …' 예외로 멈추고, 모두 통과하면 'PASS offline_catch_capture' 를 찍는다.

create function pg_temp.id(code text) returns uuid language sql immutable
  as $$ select ('00000000-0000-4000-8000-' || lpad(code, 12, '0'))::uuid $$;

create function pg_temp.expect(label text, ok boolean, got jsonb default null) returns void
  language plpgsql as $$
begin
  if ok is not true then raise exception 'FAIL %: %', label, got; end if;
end $$;

-- u 계정으로 submit_catch 호출. 사진 지문은 촬영 코드로 만든다(같은 코드 = 같은 사진).
create function pg_temp.submit(u text, cap text, lg text, len numeric, wt numeric,
                               mono bigint, wall bigint, hash text default null)
  returns jsonb language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.id(u), 'role', 'authenticated')::text, true);
  return public.submit_catch(
    p_capture_id => pg_temp.id(cap),
    p_league_id => case when lg is null then null else pg_temp.id(lg) end,
    p_image_url => 'https://example.invalid/' || cap || '.jpg',
    p_image_hash => coalesce(hash, md5(cap) || md5(cap)),
    p_aspect_ratio => 1.0, p_length => len, p_weight => wt,
    p_caption => null, p_location => null, p_lat => null, p_lng => null,
    p_mono_elapsed_ms => mono, p_wall_elapsed_ms => wall,
    p_device_captured_at => now() - interval '7 minutes');
end $$;

-- 사람: a1 호스트, a2 참가자, a3 인증 담당, a4 비참가자
insert into auth.users (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', pg_temp.id(c), 'authenticated', 'authenticated',
       'catchtest-' || c || '@nakstar.invalid', '{"provider":"email"}',
       jsonb_build_object('username', 'catchtest_' || c), now(), now()
from unnest(array['a1', 'a2', 'a3', 'a4']) as c;
update public.users set is_verifier = true where id = pg_temp.id('a3');

-- 리그: b1 진행 중 / b2 종료 30분 지남·아직 진행 중 / b3 완료 / b4 모집 중(시간 안) / b5 무게 규칙
insert into public.leagues (id, host_id, title, location, start_time, end_time, status, rule) values
  (pg_temp.id('b1'), pg_temp.id('a1'), 'T진행', 'x', now() - interval '3 hours', now() + interval '1 hour', 'in_progress', '최대어'),
  (pg_temp.id('b2'), pg_temp.id('a1'), 'T유예', 'x', now() - interval '5 hours', now() - interval '30 minutes', 'in_progress', '최대어'),
  (pg_temp.id('b3'), pg_temp.id('a1'), 'T완료', 'x', now() - interval '5 hours', now() - interval '2 hours', 'completed', '최대어'),
  (pg_temp.id('b4'), pg_temp.id('a1'), 'T모집', 'x', now() - interval '1 hour', now() + interval '2 hours', 'recruiting', '최대어'),
  (pg_temp.id('b5'), pg_temp.id('a1'), 'T무게', 'x', now() - interval '3 hours', now() + interval '1 hour', 'in_progress', '무게');
insert into public.league_participants (league_id, user_id, status)
select pg_temp.id(l), pg_temp.id('a2'), 'approved' from unnest(array['b1', 'b2', 'b3', 'b4', 'b5']) as l;

-- 1 확인됨 + 리그 시간 안 → 등록·승인·인증. 촬영 시각 = 서버 시각 − 스톱워치 차이
select pg_temp.expect('확인됨+시간 안 → approved',
  r->>'result' = 'created' and r->>'review_status' = 'approved' and (r->>'capture_verified')::boolean, r)
from (select pg_temp.submit('a2', 'c1', 'b1', 45.5, null, 600000, 600400) as r) s;
select pg_temp.expect('촬영 시각 = now − 10분', captured_at = now() - interval '10 minutes', to_jsonb(captured_at))
from public.posts where capture_id = pg_temp.id('c1');

-- 2 같은 촬영 ID 재전송 → exists, 글은 한 건
select pg_temp.expect('재전송 → exists', r->>'result' = 'exists', r)
from (select pg_temp.submit('a2', 'c1', 'b1', 45.5, null, 900000, 900000) as r) s;
select pg_temp.expect('글은 한 건', count(*) = 1, to_jsonb(count(*)))
from public.posts where capture_id = pg_temp.id('c1');

-- 3·4 종료 시각은 지났지만 아직 종료 처리 전인 리그
select pg_temp.expect('종료 전 촬영(40분 전) → approved', r->>'review_status' = 'approved', r)
from (select pg_temp.submit('a2', 'c2', 'b2', 40, null, 2400000, 2400000) as r) s;
select pg_temp.expect('종료 후 촬영(10분 전) → outside_window', r->>'reason' = 'outside_window', r)
from (select pg_temp.submit('a2', 'c3', 'b2', 40, null, 600000, 600000) as r) s;

-- 5·6·7 확인 안 됨 → 보류, 인증 없음, 촬영 시각은 폰 기록
select pg_temp.expect('두 차이가 2분 넘게 다름 → held',
  r->>'review_status' = 'held' and not (r->>'capture_verified')::boolean, r)
from (select pg_temp.submit('a2', 'c4', 'b1', 41, null, 600000, 4200000) as r) s;
select pg_temp.expect('확인 안 됨 → 폰 기록 시각', captured_at = now() - interval '7 minutes', to_jsonb(captured_at))
from public.posts where capture_id = pg_temp.id('c4');
select pg_temp.expect('스톱워치 없음 → held', r->>'review_status' = 'held', r)
from (select pg_temp.submit('a2', 'c5', 'b1', 42, null, null, 600000) as r) s;
select pg_temp.expect('스톱워치 음수(재부팅) → held', r->>'review_status' = 'held', r)
from (select pg_temp.submit('a2', 'c6', 'b1', 43, null, -5000, -5000) as r) s;

-- 8~11 거절
select pg_temp.expect('완료된 리그 → league_closed', r->>'reason' = 'league_closed', r)
from (select pg_temp.submit('a2', 'c7', 'b3', 40, null, 600000, 600000) as r) s;
select pg_temp.expect('모집 중 → not_started', r->>'reason' = 'not_started', r)
from (select pg_temp.submit('a2', 'c8', 'b4', 40, null, 600000, 600000) as r) s;
select pg_temp.expect('비참가자 → not_participant', r->>'reason' = 'not_participant', r)
from (select pg_temp.submit('a4', 'c9', 'b1', 40, null, 600000, 600000) as r) s;
select pg_temp.expect('무게 리그에 무게 없음 → invalid_input', r->>'reason' = 'invalid_input', r)
from (select pg_temp.submit('a2', 'ca', 'b5', 45, null, 600000, 600000) as r) s;
select pg_temp.expect('무게 리그 1250g → created', r->>'result' = 'created', r)
from (select pg_temp.submit('a2', 'cb', 'b5', null, 1250, 600000, 600000) as r) s;
select pg_temp.expect('개인 기록 길이 250 → invalid_input (예외가 아니라 거절)', r->>'reason' = 'invalid_input', r)
from (select pg_temp.submit('a2', 'd0', null, 250, null, 600000, 600000) as r) s;

-- 12 개인 기록 → pending + 인증 요청 + 인증 담당 투표 행
select pg_temp.expect('개인 → pending·인증',
  r->>'review_status' = 'pending' and (r->>'capture_verified')::boolean, r)
from (select pg_temp.submit('a2', 'cc', null, 38, null, 600000, 600000) as r) s;
select pg_temp.expect('인증 요청·투표 행', exists (
  select 1 from public.catch_verifications v
  join public.verification_votes vv on vv.verification_id = v.id
  where v.post_id = (select id from public.posts where capture_id = pg_temp.id('cc'))
    and v.submitter_id = pg_temp.id('a2') and vv.voter_id = pg_temp.id('a3')));

-- 13 같은 사진을 다른 촬영 ID 로 같은 리그에 → duplicate_photo
select pg_temp.expect('같은 사진 → duplicate_photo', r->>'reason' = 'duplicate_photo', r)
from (select pg_temp.submit('a2', 'cd', 'b1', 44, null, 600000, 600000, md5('c1') || md5('c1')) as r) s;

-- 14 마감된 리그여도 이미 받은 촬영 ID 는 exists (응답만 잃은 재시도)
insert into public.posts (user_id, league_id, image_url, capture_id, captured_at, capture_verified)
values (pg_temp.id('a2'), pg_temp.id('b3'), 'https://example.invalid/ce.jpg', pg_temp.id('ce'),
        now() - interval '3 hours', true);
select pg_temp.expect('마감 뒤 재전송 → exists', r->>'result' = 'exists', r)
from (select pg_temp.submit('a2', 'ce', 'b3', 45, null, 600000, 600000) as r) s;

-- 15 직접 INSERT(구버전 경로)로는 촬영 칼럼을 채울 수 없다. 리그 조과는 지금처럼 approved.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;
insert into public.posts (user_id, league_id, image_url, capture_id, captured_at, capture_verified, review_status)
values ('00000000-0000-4000-8000-0000000000a2', '00000000-0000-4000-8000-0000000000b5',
        'https://example.invalid/direct.jpg', '00000000-0000-4000-8000-0000000000cf', now(), true, 'held');
reset role;
select pg_temp.expect('직접 INSERT → 촬영 칼럼 비움·approved',
  capture_id is null and captured_at is null and capture_verified is null and review_status = 'approved', to_jsonb(p))
from public.posts p where image_url = 'https://example.invalid/direct.jpg';

-- 16 작성자는 촬영 칼럼과 촬영 글의 사진·리그·측정값을 바꿀 수 없다. 메모는 바꿀 수 있다.
set local role authenticated;
do $$
declare v_ok boolean; v_sql text;
begin
  foreach v_sql in array array[
    'update public.posts set capture_verified = true where capture_id = ''00000000-0000-4000-8000-0000000000c4''',
    'update public.posts set length = 60 where capture_id = ''00000000-0000-4000-8000-0000000000c1''',
    'update public.posts set image_url = ''https://example.invalid/swap.jpg'' where capture_id = ''00000000-0000-4000-8000-0000000000c1''',
    'update public.posts set league_id = null, is_personal_record = true where capture_id = ''00000000-0000-4000-8000-0000000000c1''',
    'update public.posts set capture_verified = true where image_url = ''https://example.invalid/direct.jpg'''
  ] loop
    v_ok := false;
    begin
      execute v_sql;
    exception when others then
      v_ok := sqlerrm like '%USE_SUBMIT_CATCH%';
    end;
    if not v_ok then raise exception 'FAIL 작성자 변경이 막히지 않음: %', v_sql; end if;
  end loop;
  update public.posts set caption = '메모' where capture_id = '00000000-0000-4000-8000-0000000000c1';
end $$;
reset role;

-- 17 실행 권한
select pg_temp.expect('authenticated 실행 가능', has_function_privilege('authenticated',
  'public.submit_catch(uuid,uuid,text,text,double precision,numeric,numeric,text,text,numeric,numeric,bigint,bigint,timestamptz)', 'execute'));
select pg_temp.expect('anon 실행 불가', not has_function_privilege('anon',
  'public.submit_catch(uuid,uuid,text,text,double precision,numeric,numeric,text,text,numeric,numeric,bigint,bigint,timestamptz)', 'execute'));

\echo PASS offline_catch_capture
```

- [ ] **Step 2: 실패를 확인한다** (비밀번호는 사용자가 입력)

Run: `PGPASSWORD='<입력>' psql "<prod>" -v ON_ERROR_STOP=1 -c 'begin' -f supabase/tests/offline_catch_capture_test.sql -c 'rollback'`
Expected: `ERROR:  function public.submit_catch(...) does not exist`

- [ ] **Step 3: 마이그레이션을 쓴다**

파일 머리 주석에는 두 가지를 적는다:
- 왜 바꾸는지: 스펙 §5-2, §5-3, §8
- 되돌리는 법: 두 트리거 함수는 `20261213142141_fix_posts_update_columns_guard.sql` 과 `20260508115651_remote_schema.sql` 의 정의로 되돌린다.

칼럼과 인덱스는 Interfaces 그대로 만든다. 나머지는 아래와 같다.

**`submit_catch` 판단 순서** (이 순서가 테스트의 기대값을 만든다):

1. `auth.uid()` 가 null 이면 `RAISE … USING ERRCODE = '28000'`.
2. `NOT is_active_user(uid)` 이면 `RAISE EXCEPTION '이용이 정지된 계정입니다.' USING ERRCODE = '42501'`. 앱의 `handleIfBanned` 가 42501 로 정지 계정을 알아본다.
3. 같은 `capture_id` 의 글이 이미 있으면:
   - 작성자가 다르면 `RAISE`.
   - 같으면 그 글로 `exists` 를 반환한다.
   - 이 검사는 리그 검사보다 **먼저** 한다. 응답만 잃은 재시도가 마감 뒤에 와도 성공해야 하기 때문이다.
4. 촬영 시각을 정한다.
   - `verified := p_mono_elapsed_ms IS NOT NULL AND p_mono_elapsed_ms >= 0 AND abs(p_mono_elapsed_ms - p_wall_elapsed_ms) <= 120000`
   - `captured_at := CASE WHEN verified THEN now() - p_mono_elapsed_ms * interval '1 millisecond' ELSE p_device_captured_at END`
   - 측정값 범위는 리그와 개인 기록 모두 검사한다. `p_length` 가 있으면 (0, 200] 이어야 하고, `p_weight` 가 있으면 0 보다 커야 한다. 아니면 → `invalid_input`. 이 검사가 없으면 `chk_posts_length` 위반 예외가 나서, 앱이 같은 항목을 끝없이 다시 보낸다.
5. 리그 조과(`p_league_id` 가 있음)는 차례로 검사한다.
   - (a) 리그가 없으면 → `league_closed`
   - (b) 승인된 참가자가 아니면 → `not_participant`
   - (c) `recruiting` 이면 → `not_started`. `in_progress` 가 아니면 → `league_closed`
   - (d) 측정값: `rule = '무게'` 이면 `p_weight > 0`, 아니면 `p_length > 0` 이어야 한다. 아니면 → `invalid_input`
   - (e) verified 인데 `captured_at` 이 `[start_time, end_time]` 밖이면 → `outside_window`
   - (f) 통과하면 review_status 는 verified 일 때 `approved`, 아닐 때 `held` 다.
6. 개인 기록은 검사 없이 넣는다. review_status 는 트리거가 `pending` 으로 정한다.
7. 글을 INSERT 한다.
   - 값: `user_id = uid`, `fish_type '배스'`, `catch_count 1`, `is_deleted false`, `is_personal_record = (p_league_id IS NULL)`, `is_lunker = coalesce(p_length, 0) >= 50`, 그 밖의 `p_*` 값, 촬영 칼럼 3개
   - score 는 `trg_calc_post_score` 가 계산한다.
   - `unique_violation` 이 나면 제약 이름을 본다(`GET STACKED DIAGNOSTICS`).
     - `posts_capture_id_unique` → 3번처럼 `exists` 를 반환한다.
     - image_hash 인덱스 → `duplicate_photo` 를 반환한다.
8. 개인 기록이면 같은 트랜잭션에서 인증 요청을 만든다.
   - `catch_verifications(post_id, submitter_id)` 를 만든다.
   - `users.is_verifier = true AND id <> uid` 인 사람 모두에게 `verification_votes(verification_id, voter_id)` 를 만든다.
   - 결과는 `verification_repository.dart:14` 와 같다.
9. `created` 를 반환한다. 반환값은 `INSERT … RETURNING id, review_status, captured_at, capture_verified` 로 받은 값으로 만든다. 개인 기록의 `pending` 은 트리거가 정하기 때문이다.

**`enforce_initial_review_status()`** (SECURITY INVOKER 그대로):
- `privileged := current_user IN ('postgres','supabase_admin') OR auth.role() = 'service_role'`
- privileged 가 아니면 `capture_id`, `captured_at`, `capture_verified` 를 null 로 비운다. 직접 INSERT 로 인증 표시를 꾸밀 수 없게 하기 위해서다.
- review_status 는 이렇게 정한다:
  - 개인 기록 → `pending`
  - 그 외: privileged 이고 `NEW.review_status = 'held'` 이면 그대로 둔다. 아니면 `approved`.

**`enforce_posts_update_columns()`** (SECURITY INVOKER 그대로). 작성자 분기의 `RETURN NEW` 앞에 두 검사를 더한다. 둘 다 거부 메시지에 `USE_SUBMIT_CATCH` 를 넣는다.
- 촬영 칼럼 3개 중 하나라도 바뀌면 거부한다.
- `OLD.capture_id IS NOT NULL` 인 글에서 다음 칼럼이 하나라도 바뀌면 거부한다: `image_url`, `image_urls`, `media`, `video_url`, `image_hash`, `league_id`, `is_personal_record`, `length`, `weight`
- 비소유자 분기는 이미 `review_status` 외 모든 칼럼을 막으므로 그대로 둔다.

- [ ] **Step 4: 드라이런한다** — 마이그레이션과 테스트를 한 트랜잭션에서 돌리고 되돌린다.

Run: `PGPASSWORD='<입력>' psql "<prod>" -v ON_ERROR_STOP=1 -c 'begin' -f supabase/migrations/<타임스탬프>_offline_catch_capture.sql -f supabase/tests/offline_catch_capture_test.sql -c 'rollback'`
Expected: 마지막 줄 `PASS offline_catch_capture`

- [ ] **Step 5: prod 에 적용하고 다시 확인한다**

Run: `PGPASSWORD='<입력>' psql "<prod>" -v ON_ERROR_STOP=1 -1 -f supabase/migrations/<타임스탬프>_offline_catch_capture.sql`, 이어서 Step 2 명령
Expected: 적용 오류 없음, `PASS offline_catch_capture`. 시나리오 15 가 통과했으므로 구버전 앱의 직접 등록은 지금처럼 된다.

- [ ] **Step 6: 커밋한다** (허락 시) — `git add supabase/migrations/*_offline_catch_capture.sql supabase/tests/offline_catch_capture_test.sql` / `feat(db): 오프라인 조과용 촬영 칼럼과 submit_catch (prod 적용)`

---

### Task 2: 글 모델과 조회에 촬영 시각 추가, 심사 탭에 표시

**Files:**
- Modify: `lib/features/feed/data/post_model.dart` (+ 생성 파일)
- Modify: `lib/features/league/data/league_repository.dart:373` (getLeagueCatchesForReview), `:427` (getUserLeaguePosts)
- Modify: `lib/features/profile/data/profile_repository.dart:186` (getMyPersonalRecords)
- Modify: `lib/features/feed/data/feed_repository.dart:155` (fetchPostById)
- Modify: `lib/features/league/presentation/widgets/catch_review_item.dart`
- Test: `test/features/league/catch_review_capture_time_test.dart`

**Interfaces:**
- Consumes: Task 1 의 칼럼
- Produces: `Post.capturedAt` (`DateTime?`, json `captured_at`), `Post.captureVerified` (`bool?`, json `capture_verified`). 위 네 조회의 select 에 `captured_at, capture_verified` 를 더한다.

- [ ] **Step 1: 실패하는 테스트를 쓴다** (`CatchReviewItem` 을 MaterialApp 으로 감싸 그린다)

```dart
final t = DateTime.utc(2026, 12, 13, 21, 32);
String line(DateTime t) => '촬영 ${DateFormat('MM.dd HH:mm').format(t.toLocal())}';
testWidgets('확인 안 된 촬영은 촬영 시각과 "확인 안 됨"을 보여 준다', …);
//   Post(capturedAt: t, captureVerified: false) → find.textContaining(line(t)) 하나, find.textContaining('확인 안 됨') 하나
testWidgets('확인된 촬영은 "확인 안 됨"이 없다', …);
//   captureVerified: true → find.textContaining(line(t)) 하나, find.textContaining('확인 안 됨') 없음
testWidgets('예전 글(촬영 시각 없음)은 촬영 줄이 없다', …);
//   capturedAt: null → find.textContaining('촬영 ') 없음
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/league/catch_review_capture_time_test.dart` → FAIL (`capturedAt` 이 정의되지 않음)
- [ ] **Step 3: 구현한다**
  - 두 필드를 추가하고 build_runner 로 생성 파일을 다시 만든다. 네 조회의 select 를 고친다.
  - 심사 항목에는 이름 아래에 `촬영 MM.dd HH:mm` 을 보여 준다(`AppTextStyles.bodySm`). 확인 안 된 글은 그 뒤에 `· 확인 안 됨`(`AppColors.warning`)을 붙인다.
- [ ] **Step 4: 통과를 확인한다** — 같은 명령 → PASS
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(league): 심사 탭에 촬영 시각과 '확인 안 됨' 표시`

---

### Task 3: 촬영 시각 도장 (네이티브 스톱워치, `CaptureStamp`, `CatchCamera`)

**Files:**
- Create: `lib/core/services/capture_clock.dart`
- Modify: `android/app/src/main/kotlin/com/glution/nakstar/MainActivity.kt`
- Modify: `ios/Runner/AppDelegate.swift`
- Modify: `lib/core/services/catch_camera_service.dart`
- Modify: `takePhoto` 를 부르는 곳. 컴파일만 맞추고 `.file` 을 쓴다.
  - `league_detail_screen.dart:1029`
  - `my_league_screen.dart:965`
  - `league_catch_screen.dart:69`
  - `personal_catch_screen.dart:126`
- Test: `test/core/services/capture_clock_test.dart`. `test/core/services/catch_camera_service_test.dart` 도 고친다.

**Interfaces:**
- Produces:
  - `abstract interface class MonotonicClock { Future<int> elapsedMs(); }`
  - `class PlatformMonotonicClock implements MonotonicClock`
    - `const PlatformMonotonicClock()`
    - `static const channel = MethodChannel('nakstar/monotonic_clock')`
    - 메서드 `'elapsedRealtimeMs'` → int(ms)
  - `@immutable class CaptureStamp`
    - `const CaptureStamp({required int? monoMs, required int wallMs})`
    - `DateTime get deviceTime`
    - `static Future<CaptureStamp> take(MonotonicClock clock, {DateTime Function() wall = DateTime.now})`: 스톱워치를 못 읽으면 `monoMs: null` 로 만든다. 예외를 밖으로 내지 않는다.
  - `({int? monoMs, int wallMs}) elapsedSince(CaptureStamp at, CaptureStamp now)`: 한쪽 monoMs 라도 null 이면 결과의 monoMs 도 null 이다.
  - `@immutable class CapturedPhoto { final File file; final CaptureStamp stamp; }`
  - `RecoveredCapture` 에 `final CaptureStamp stamp` 를 더한다.
  - `matchLostCapture` 에 `required CaptureStamp stamp` 인자를 더한다.
  - `static MonotonicClock CatchCamera.clock`: 기본값은 `PlatformMonotonicClock()`. 테스트에서 바꿀 수 있다.
  - `static Future<CapturedPhoto?> CatchCamera.takePhoto({required CatchKind kind, String? leagueId})`: 카메라가 파일을 돌려준 **직후** 도장을 찍는다. 유실 데이터 경로에서도 같다.
  - `static Future<RecoveredCapture?> CatchCamera.recover()`: 복구한 순간에 도장을 찍는다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```dart
test('PlatformMonotonicClock 은 채널 값(ms)을 돌려준다'); // setMockMethodCallHandler(channel, 'elapsedRealtimeMs' → 123456) → 123456
test('CaptureStamp.take 는 스톱워치를 못 읽어도 폰 시각으로 도장을 찍는다'); // clock 예외, wall = 1765700000000 → monoMs null, wallMs 1765700000000
test('elapsedSince: 10분 뒤'); // (1000, W) → (601000, W+600000) = (monoMs: 600000, wallMs: 600000)
test('elapsedSince: 재부팅으로 스톱워치가 줄어도 음수를 그대로 보낸다'); // (900000, W) → (5000, W+60000) = monoMs -895000
test('elapsedSince: 한쪽이 null 이면 monoMs null');
// catch_camera_service_test: 기존 matchLostCapture 호출에 stamp 를 넘긴다. 아래 하나를 더한다.
test('복구한 사진에는 넘겨준 복구 순간의 도장이 붙는다'); // r!.stamp.wallMs == 넘긴 값
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/core/services/` → FAIL (`capture_clock.dart` 가 없음)
- [ ] **Step 3: 구현한다**
  - Dart 쪽은 위 시그니처대로 만든다.
  - **Android** `MainActivity.kt`:
    - `configureFlutterEngine` 을 재정의하고, `flutterEngine.dartExecutor.binaryMessenger` 에 `MethodChannel("nakstar/monotonic_clock")` 을 건다.
    - `"elapsedRealtimeMs"` 는 `result.success(SystemClock.elapsedRealtime())` 로 답하고, 그 밖의 메서드는 `notImplemented()` 로 답한다.
  - **iOS** `AppDelegate.swift`:
    - `didInitializeImplicitFlutterEngine` 안에서 `GeneratedPluginRegistrant` 다음에 채널을 만든다: `FlutterMethodChannel(name: "nakstar/monotonic_clock", binaryMessenger: engineBridge.applicationRegistrar.messenger())`
    - 값은 `NSNumber(value: clock_gettime_nsec_np(CLOCK_MONOTONIC) / 1_000_000)` 로 답한다.
    - **`ProcessInfo.systemUptime` 과 `CLOCK_UPTIME_RAW` 는 쓰지 않는다.** 둘 다 잠든 시간을 빼서, 화면을 끈 동안의 시간이 사라진다.
- [ ] **Step 4: 통과를 확인한다** — 같은 명령 → PASS. 네이티브 코드는 빌드해야 확인된다. 사용자가 빌드를 요청할 때 "출시 전 실기기 점검" 1번으로 함께 확인한다.
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(camera): 촬영 순간에 스톱워치·폰 시각 도장을 찍는다`

---

### Task 4: 보관함 모델과 저장소

**Files:**
- Create: `lib/features/catch_box/data/capture_target.dart`
- Create: `lib/features/catch_box/data/catch_box_item.dart` (+ freezed·json 생성 파일)
- Create: `lib/features/catch_box/data/catch_box_store.dart`
- Test: `test/features/catch_box/catch_box_item_test.dart`, `test/features/catch_box/catch_box_store_test.dart`

**Interfaces:**
- Consumes: `CatchKind`, `CaptureStamp` (Task 3), `League`
- Produces:
  - `CaptureTarget` (`@immutable`)
    - 생성자: `const CaptureTarget.personal()`, `CaptureTarget.league(League l)`, `const CaptureTarget.unknownLeague(String leagueId)`(복구 때 캐시에 없는 리그)
    - 필드: `kind`, `leagueId`, `leagueTitle`, `leagueRule`, `leagueEndTime`
    - `String get label`: 개인 → `'개인 기록'`, 리그 → `leagueTitle ?? '리그 조과'`
    - `bool get isWeightRule`: `leagueRule == '무게'`
  - `enum CatchBoxStatus { draft, queued, uploading, failed, rejected }`
  - `enum CatchRejectReason { notParticipant, notStarted, leagueClosed, outsideWindow, duplicatePhoto, invalidInput }`
  - `CatchBoxItem` (freezed + json)
    - 필드: `id`(촬영 ID), `userId`, `kind`, `leagueId?`, `leagueTitle?`, `leagueRule?`, `leagueEndTime?`, `photoFile`(보관함 폴더 안의 **파일 이름만**), `aspectRatio?`, `monoAtCaptureMs?`, `wallAtCaptureMs`, `length?`, `weight?`, `caption?`, `lat?`, `lng?`, `location?`, `status = draft`, `rejectReason?`, `attempts = 0`, `nextAttemptAt?`, `imageHash?`, `uploadedImageUrl?`
    - getter: `CaptureStamp get stamp`, `CaptureTarget get target`, `bool get isPending`(`status != rejected`)
    - `CatchBoxItem retarget(CaptureTarget t)`: kind 와 리그 칸 4개만 바꾼다.
  - `String newCaptureId()`: `Random.secure()` 로 만든 UUID v4
  - `CatchBoxStore({Future<Directory> Function()? baseDir})`
    - 기본 폴더는 `getApplicationSupportDirectory()`, 보관함은 `<base>/catch_box/`
    - `Stream<void> get changes`
    - `Future<CatchBoxItem> add({required String userId, required CaptureTarget target, required File photo, required CaptureStamp stamp, double? aspectRatio})`
    - `Future<List<CatchBoxItem>> list(String userId)`: 그 계정 것만, `wallAtCaptureMs` 오름차순
    - `Future<File> photoOf(CatchBoxItem item)`, `Future<void> put(CatchBoxItem item)`, `Future<void> remove(CatchBoxItem item)`
  - 저장 규칙:
    - 사진은 `<box>/{id}.jpg` 로 **복사한 뒤 원본을 지운다**. 이름 바꾸기(rename)는 저장소가 다르면 실패할 수 있어서 쓰지 않는다.
    - JSON 은 `{id}.json.tmp` 에 쓴 뒤 `{id}.json` 으로 이름을 바꾼다.
    - 읽을 수 없는 JSON 은 건너뛴다. 그 항목의 사진은 지우지 않는다.
    - add, put, remove 뒤에는 `changes` 로 알린다.

- [ ] **Step 1: 실패하는 테스트를 쓴다** (temp 폴더를 쓰고, 사진은 바이트 몇 개짜리 `.jpg` 면 된다)

```dart
// catch_box_item_test
test('JSON 왕복'); // 모든 필드가 그대로 돌아온다(enum, DateTime 포함)
test('retarget 은 종류와 리그 칸만 바꾼다'); // 리그 항목 → personal: leagueId/Title/Rule/EndTime null, length·stamp 그대로
test('newCaptureId 는 UUID v4 형식이고 매번 다르다'); // RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')
// catch_box_store_test
test('add: 사진을 보관함 폴더로 옮기고 촬영 정보를 남긴다'); // <base>/catch_box/{id}.jpg 존재, 원본 없음, status draft, monoAtCaptureMs·wallAtCaptureMs·leagueId 보존, photoFile == '{id}.jpg'
test('list: 그 계정 것만, 찍은 순서대로'); // u1 2건(W+2, W+1), u2 1건 → list('u1') = [W+1, W+2]
test('put 은 덮어쓰고 remove 는 json 과 사진을 둘 다 지운다');
test('깨진 json 은 건너뛴다'); // {x}.json = '{not json' → list 에 없음, 예외 없음
test('저장 경로가 바뀌어도 사진을 찾는다'); // 폴더 A 에서 add → A 를 B 로 복사 → CatchBoxStore(baseDir: B).photoOf(item) 존재
test('changes 는 add·put·remove 때 알린다'); // emitsInOrder 3번
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/catch_box/` → FAIL (파일 없음)
- [ ] **Step 3: 구현한다.** 위 시그니처대로 만들고 build_runner 를 돌린다.
- [ ] **Step 4: 통과를 확인한다** — 같은 명령 → PASS
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(catch-box): 앱 전용 폴더 보관함 모델과 저장소`

---

### Task 5: 내 리그 캐시, 촬영 후보, 스플래시 대기 제한

**Files:**
- Modify: `pubspec.yaml`: `shared_preferences: ^2.5.3` 추가
- Create: `lib/features/catch_box/data/my_league_cache.dart`
- Modify: `lib/features/league/data/league_repository.dart:305`: getMyJoinedLeagues 의 select 에 `rule` 을 더한다(지금은 없어서 무게 리그를 알 수 없다).
- Modify: `lib/features/league/data/league_repository.dart:824-829`: `myJoinedLeagues` 프로바이더
- Modify: `lib/core/presentation/screens/splash_screen.dart:103`
- Test: `test/features/catch_box/my_league_cache_test.dart`

**Interfaces:**
- Produces:
  - `class MyLeagueCache`
    - `const MyLeagueCache()`
    - `Future<void> save(String userId, List<League> leagues)`, `Future<List<League>> load(String userId)`
    - 키 `'my_league_cache.<userId>'`, 값은 `League.toJson` 목록
  - `List<League> captureCandidates(List<League> leagues, DateTime now)`: 아래 둘 중 하나면 후보다. `completed`/`canceled` 는 절대 후보가 아니다.
    - `status == 'in_progress' && now < endTime`
    - `status == 'recruiting' && startTime <= now < endTime`
  - `League? pickCaptureLeague(List<League> leagues, DateTime now)`: `pickLiveLeague(leagues, now)` 결과가 있으면 그것을 고른다(라이브 바와 같은 리그, 스펙 §5-5). 없으면 후보 중 종료 시각이 가장 이른 것
  - `myJoinedLeagues` 프로바이더
    - 계정은 `ref.read(currentUserProvider)?.id` 로 읽는다. watch 하지 않는다. 토큰이 갱신될 때마다 다시 불러오지 않게 하기 위해서다.
    - 서버 조회가 성공하면 `save` 하고 그 목록을 돌려준다.
    - 실패하면 `load` 한 목록을 돌려준다. 캐시가 비어 있으면 원래 오류를 다시 던진다.
  - 캐시에는 참가가 **승인된** 리그만 들어간다. `getMyJoinedLeagues` 가 이미 `status = 'approved'` 로 거른다.

- [ ] **Step 1: 실패하는 테스트를 쓴다** (`SharedPreferences.setMockInitialValues({})`)

```dart
test('save/load 왕복: 규칙·시작·종료·상태 보존');
test('계정별로 따로 저장한다');
test('후보: 진행 중이고 종료 전');
test('후보: 모집 중이어도 리그 시간 안이면 포함 (오프라인 동안 시작됐을 수 있다)');
test('후보 아님: 모집 중인데 시작 전 / 종료 시각 지남 / 완료 / 취소');
test('pickCaptureLeague: 진행 중 리그가 있으면 종료가 더 이른 모집 중 후보가 있어도 진행 중 리그를 고른다'); // == pickLiveLeague (live_league_bar.dart:19)
test('pickCaptureLeague: 진행 중이 없으면 시간 안의 모집 중 리그 중 종료가 이른 것, 후보가 없으면 null');
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/catch_box/my_league_cache_test.dart` → FAIL
- [ ] **Step 3: 구현한다**
  - `flutter pub get` 으로 패키지를 받는다.
  - 위 함수들을 만들고, select 와 프로바이더를 고친 뒤 build_runner 를 돌린다.
  - **스플래시:** `authRepo.loginBlockReason()` 에 `.timeout(const Duration(seconds: 4))` 를 붙인다. 시간이 넘으면 기존 catch 경로를 탄다. 로그인 상태면 피드로 간다. 이 변경은 실기기 점검 2번으로 확인한다.
- [ ] **Step 4: 통과를 확인한다** — 같은 명령 → PASS
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(catch-box): 인터넷 없이도 쓰는 내 리그 캐시와 촬영 후보`

---

### Task 6: 조과 제출 저장소 (사진 올리기, `submit_catch` 호출)

**Files:**
- Create: `lib/features/catch_box/data/catch_submit_repository.dart`
- Test: `test/features/catch_box/catch_submit_repository_test.dart`

**Interfaces:**
- Consumes: Task 1 RPC, `CatchRejectReason` (Task 4)
- Produces:
  - `sealed class SubmitOutcome`
  - `final class SubmitAccepted extends SubmitOutcome { String postId; String reviewStatus; bool captureVerified; DateTime capturedAt; bool existed; }`
  - `final class SubmitRejected extends SubmitOutcome { CatchRejectReason reason; }`
  - `SubmitOutcome parseSubmitOutcome(Map<String, dynamic> json)`: 모르는 값이면 `FormatException`
  - `@immutable class CatchSubmitRequest`
    - 필드: `captureId`, `leagueId?`, `imageUrl`, `imageHash`, `aspectRatio?`, `length?`, `weight?`, `caption?`, `location?`, `lat?`, `lng?`, `int? monoElapsedMs`, `int wallElapsedMs`, `DateTime deviceCapturedAt`
    - `Map<String, dynamic> toParams()`: 키는 Task 1 의 `p_*` 이름 그대로, 시각은 `toUtc().toIso8601String()`
  - `bool isStorageAlreadyExists(Object e)`: 아래 둘 중 하나면 true
    - `StorageException` 이고 `statusCode == '409'`
    - 메시지에 `already exists` 또는 `Duplicate` 가 있음
  - `abstract interface class CatchSubmitApi`
    - `Future<String> uploadPhoto({required String userId, required String captureId, required File photo})`
    - `Future<SubmitOutcome> submit(CatchSubmitRequest r)`
    - `Future<void> discardPhoto(String imageUrl)`
  - `class CatchSubmitRepository implements CatchSubmitApi { CatchSubmitRepository(SupabaseClient client); }`
    - `uploadPhoto`:
      - `compressForUpload(photo, maxDimension: 1280)` 로 줄인 뒤 `posts/{userId}_{captureId}.jpg` 에 `upsert: false` 로 올린다.
      - `isStorageAlreadyExists` 면 이미 올라간 것으로 보고 같은 공개 URL 을 돌려준다.
      - 압축한 임시 파일만 지운다. **보관함 사진은 건드리지 않는다.**
    - `discardPhoto`: `removePostStorageFiles` 로 지운다. 실패해도 무시한다(best-effort).

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```dart
test('created/exists → SubmitAccepted'); // existed false/true, capturedAt 파싱, captureVerified
test('거절 이유 6개를 모두 enum 으로 바꾼다'); // not_participant→notParticipant … invalid_input→invalidInput
test('모르는 result 나 reason 은 FormatException');
test('toParams: p_* 키 14개, 리그 없으면 p_league_id null, 시각은 UTC ISO');
test('isStorageAlreadyExists: 409 는 true, 400 다른 메시지·일반 예외는 false');
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/catch_box/catch_submit_repository_test.dart` → FAIL
- [ ] **Step 3: 구현한다**
- [ ] **Step 4: 통과를 확인한다** — PASS
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(catch-box): 같은 이름 재업로드에 안전한 조과 제출 저장소`

---

### Task 7: 자동 업로더와 프로바이더

**Files:**
- Create: `lib/features/catch_box/data/catch_box_uploader.dart`
- Create: `lib/features/catch_box/data/catch_box_providers.dart` (+ 생성 파일)
- Create: `lib/core/utils/placemark_text.dart`
- Test: `test/features/catch_box/catch_box_uploader_test.dart`

**Interfaces:**
- Consumes: Task 3, 4, 6, `computeImageHash`, `isBannedWriteError`/`handleIfBanned`
- Produces:
  - `Duration backoffFor(int attempts)`: 1 → 30초, 2 → 1분, 3 → 2분, 4 → 5분, 5 이상 → 10분
  - `@immutable class UploadRunResult { int uploaded; Set<String> leagueIds; bool personal; int rejected; int failed; static const empty; }`
  - `abstract interface class GalleryCopier { Future<void> saveCopy(CatchBoxItem item, File photo, SubmitAccepted accepted); }`
  - `class NoGalleryCopy implements GalleryCopier { const NoGalleryCopy(); }`: Task 14 에서 진짜 구현으로 바꾼다.
  - `typedef ReverseGeocoder = Future<String?> Function(double lat, double lng);`
  - `class CatchBoxUploader`
    - 생성자: `CatchBoxUploader({required CatchBoxStore store, required CatchSubmitApi api, required MonotonicClock clock, required GalleryCopier gallery, required ReverseGeocoder geocode, DateTime Function() now = DateTime.now})`
    - `Stream<UploadRunResult> get results`
    - `Future<UploadRunResult> run(String userId, {bool force = false})`
    - `Future<Duration?> nextRetryIn(String userId)`
  - `String? placemarkText(Placemark p)`: 시·도 → 시·군·구 → 동 → 길 순서로 잇고, 연속 중복은 뺀다(`personal_catch_screen.dart:95` 와 같은 규칙).
  - `Future<String?> reverseGeocodeText(double lat, double lng)`: 실패하면 null
  - 프로바이더
    - `@Riverpod(keepAlive: true) CatchBoxStore catchBoxStore(…)`
    - `@Riverpod(keepAlive: true) CatchSubmitRepository catchSubmitRepository(…)`: `CatchSubmitRepository(Supabase.instance.client)`
    - `@Riverpod(keepAlive: true) CatchBoxUploader catchBoxUploader(…)`: `catchSubmitRepositoryProvider`, `PlatformMonotonicClock()`, `NoGalleryCopy()`, `reverseGeocodeText` 로 만든다.
    - `@riverpod Stream<List<CatchBoxItem>> catchBoxItems(…)`: 계정은 `authStateProvider.select((a) => a.valueOrNull?.session?.user.id)` 로 본다. 처음 한 번, 그리고 `store.changes` 마다 `list(uid)` 를 내보낸다.
    - `Future<UploadRunResult?> kickCatchBoxUpload(WidgetRef ref, {String? userId, bool force = false})`
      - ref 는 **부르는 순간에만** 읽는다. 그래야 화면이 닫힌 뒤에도 안전하다.
      - 정지 계정 오류는 `handleIfBanned` 로 넘긴다.
- `run` 동작 (테스트가 이것을 고정한다):
  - **보내는 대상:** 그 계정의 `queued`, `failed`, 그리고 지난 실행이 끊겨 남은 `uploading`. force 가 아니면 `nextAttemptAt` 이 지난 것만 보낸다. `draft` 와 `rejected` 는 보내지 않는다. 찍은 순서대로 한 장씩 보낸다.
  - **중복 실행:** 실행 중에 `run` 이 또 불리면, 지금 실행이 끝난 뒤 **한 번 더** 돈다. 두 실행이 동시에 돌지 않는다.
  - **한 장 처리 순서:**
    1. `uploading` 으로 저장한다.
    2. `imageHash` 가 없으면 계산해서 저장한다.
    3. `uploadedImageUrl` 이 없으면 `uploadPhoto` 로 올리고 저장한다.
    4. 개인 기록이고 location 이 비었고 좌표가 있으면 `geocode` 로 주소를 채운다.
    5. `CaptureStamp.take(clock)` 로 지금 도장을 찍고 `elapsedSince` 로 차이를 구한다.
    6. `submit` 한다.
  - **결과별 처리:**
    - `SubmitAccepted` → `gallery.saveCopy` 를 부르고(실패는 기록만), `store.remove` 한다.
    - `SubmitRejected(notStarted)` → `failed` 로 둔다. `attempts + 1`, `nextAttemptAt = now + backoffFor(attempts)`, `rejectReason` 은 남긴다.
    - 그 밖의 `SubmitRejected` → `rejected` 와 `rejectReason` 을 저장한다. 자동으로 다시 보내지 않는다.
    - 예외: `isBannedWriteError` 면 그 항목을 `queued` 로 돌려 놓고 예외를 밖으로 던진다. 그 밖의 예외는 `failed`, `attempts + 1`, `nextAttemptAt` 을 저장한다.
  - **끝나면:** `results` 로 `UploadRunResult` 를 내보낸다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

테스트 파일 안에 가짜 객체 셋을 둔다:
- `FakeApi`: 호출을 기록하고, submit 결과나 예외를 정할 수 있다. 동시에 몇 번 submit 되는지(동시 submit 수)도 센다.
- `FakeClock(int? ms)`: null 이면 예외를 던진다.
- `FakeGallery`: 저장 횟수를 센다.

준비 값:
- `W0 = 1765700000000`, now 는 `W0 + 600000`, clock 은 601000.
- 항목은 `store.add(stamp: CaptureStamp(monoMs: 1000, wallMs: W0))` 뒤 `put(status: queued, length: 45)` 로 만든다.

```dart
test('확인 응답 전에는 사진을 지우지 않는다'); // submit SocketException → failed, attempts 1, 사진 파일 존재
test('성공하면 보관함에서 빠지고 갤러리 사본을 한 번 만든다'); // list 비어 있음, gallery.saved == 1, result.uploaded == 1
test('사진은 올라갔는데 글 저장이 끊기면, 다시 보낼 때 사진은 또 올리지 않는다'); // run 실패 → run(force) 성공, uploadPhoto 호출 1번
test('응답만 잃은 재시도는 exists 로 받고 보관함에서 빠진다'); // SubmitAccepted(existed: true)
test('입력 전·거절된 항목은 보내지 않는다'); // draft·rejected → submit 0번
test('다른 계정 항목은 보내지 않는다'); // u2 항목 → run('u1') 에서 submit 0번
test('리그 마감 거절은 rejected 로 남고 다음 실행에서도 보내지 않는다');
test('시작 전 리그는 failed 로 두고 30초 뒤에 다시 보낸다'); // nextAttemptAt == now+30s, now+10s run → 0번, now+31s run → 1번
test('backoffFor: 30초, 1분, 2분, 5분, 10분에서 멈춘다'); // 1..6
test('force 는 간격을 무시한다');
test('스톱워치·폰 시계 차이를 보낸다'); // monoElapsedMs 600000, wallElapsedMs 600000, deviceCapturedAt == W0
test('스톱워치를 못 읽으면 monoElapsedMs 는 null 로 보낸다'); // FakeClock(null)
test('개인 기록: 좌표만 있으면 올릴 때 주소를 채운다'); // geocode → '충북 진천군' → request.location
test('중간에 꺼져 uploading 으로 남은 항목도 다음 실행에서 보낸다');
test('run 중에 다시 부르면 겹치지 않고, 끝난 뒤 한 번 더 돈다'); // 동시 submit 최대 1, 첫 실행 중 넣은 항목도 보냄
test('정지 계정 오류는 항목을 대기로 돌리고 밖으로 던진다'); // PostgrestException(code '42501') → throwsA, status queued
test('placemarkText 는 연속 중복을 뺀다'); // ('서울특별시','서울특별시','역삼동',null) → '서울특별시 역삼동'
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/catch_box/catch_box_uploader_test.dart` → FAIL
- [ ] **Step 3: 구현하고 build_runner 를 돌린다**
- [ ] **Step 4: 통과를 확인한다** — PASS
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(catch-box): 받았다는 답을 받은 뒤에만 지우는 자동 업로더`

---

### Task 8: 조과 등록이 보관함을 거친다 (입력 화면 3개, 앨범 업로드 제거, 복구를 보관함으로)

**Files:**
- Modify: `lib/features/league/presentation/screens/league_catch_screen.dart`
  - 생성자를 `required CatchBoxItem item` 으로 바꾼다.
  - 사진을 다시 찍는 기능과 쓰지 않는 `_pickFromGallery` 를 없앤다.
- Modify: `lib/features/my_league/presentation/screens/personal_catch_screen.dart`
  - 생성자를 `required CatchBoxItem item` 으로 바꾼다.
  - 카메라/갤러리 선택 시트를 없앤다.
  - 항목에 좌표가 있으면 위치를 자동으로 다시 잡지 않는다.
- Modify: `lib/features/my_league/presentation/screens/personal_catch_batch_screen.dart`: 생성자를 `required List<CatchBoxItem> items` 로 바꾼다.
- Modify: `lib/features/league/presentation/screens/league_detail_screen.dart:986-1040`
  - 앨범 버튼을 지운다.
  - 카메라는 `takePhoto` → `store.add(CaptureTarget.league(league))` → `LeagueCatchScreen(item)` 순서로 바꾼다.
- Modify: `lib/features/my_league/presentation/screens/my_league_screen.dart:920-976`
  - 앨범 버튼과 `_kMaxBatchPhotos` 를 지운다.
  - 카메라는 `takePhoto` → `add(personal)` → `personalCatch` 화면으로 바꾼다.
- Modify: `lib/features/league/presentation/screens/league_create_screen.dart:91,159,290,334,1726-1740`
  - `_allowGallery` 와 스위치를 지운다.
  - 만들기와 수정 모두 `allowGallery: false` 로 보낸다.
- Modify: `lib/core/presentation/screens/main_screen.dart:88-125`
  - 복구한 사진은 `store.add` 로 보관함에 넣고 `AppSnackBar.info('촬영한 조과 사진을 보관함에 넣었어요')` 를 띄운다.
  - 리그는 캐시에서 찾고, 없으면 `CaptureTarget.unknownLeague(id)` 로 넣는다.
  - `_reopenLeagueCatch` 를 지운다.
- Modify: `lib/core/router/app_router.dart:138-160`: extra 를 `CatchBoxItem` 과 `List<CatchBoxItem>` 으로 바꾼다.
- Modify: `lib/features/my_league/presentation/screens/album_bundle_share_screen.dart`: "리그 태그" 영역과 `_selectedLeagueId` 를 지운다. 항상 `leagueId: null` 로 공유한다(위 "계획에서 정한 것" 15번).
- Test: `test/features/catch_box/catch_input_test.dart`

**Interfaces:**
- Consumes: `catchBoxStoreProvider`, `catchBoxUploaderProvider`, `kickCatchBoxUpload` (Task 7), `MyLeagueCache` (Task 5)
- Produces:
  - `LeagueCatchScreen({required CatchBoxItem item})`
  - `PersonalCatchScreen({required CatchBoxItem item})`
  - `PersonalCatchBatchScreen({required List<CatchBoxItem> items})`
- "등록" 동작:
  - 입력값(length, weight, caption, location, lat, lng)을 항목에 넣고 `status: queued, attempts: 0, nextAttemptAt: null, rejectReason: null` 로 `put` 한다.
  - `unawaited(kickCatchBoxUpload(ref, userId: item.userId))` 로 업로드를 시작한다.
  - `pop(true)` 하고 `AppSnackBar.success(context, '보관함에 넣었어요. 인터넷이 되면 자동으로 올라가요')` 를 띄운다.
  - 일괄 화면은 길이를 적은 것만 넣는다. 공통 메모와 공통 위치 글자는 모든 항목에 붙인다. 좌표는 항목마다 찍을 때 잡은 값을 그대로 둔다.
  - 개인 기록 화면(한 장·일괄)은 항목에 좌표가 있으면 위치를 자동으로 다시 잡지 않는다. 주소 글자가 비어 있으면 올릴 때 채운다(Task 7).
  - 측정값 규칙은 지금과 같다(위 "계획에서 정한 것" 4번).

- [ ] **Step 1: 실패하는 테스트를 쓴다**
  - 프로바이더를 바꿔 끼운다: `catchBoxStoreProvider` 는 temp 폴더 저장소로, `catchBoxUploaderProvider` 는 `run` 이 `UploadRunResult.empty` 를 돌려주는 하위 클래스로.
  - 항목은 좌표를 가진 채로 만든다. 그래야 위치 동의 호출이 나가지 않는다.

```dart
testWidgets('리그: 길이를 넣고 등록하면 그 값으로 대기 상태가 된다'); // '48.5' → status queued, length 48.5
testWidgets('무게 리그는 "무게 (g)" 로 받아 weight 에 넣는다'); // leagueRule '무게', '1250' → weight 1250, length null
testWidgets('리그: 측정값이 없으면 등록되지 않는다'); // status draft 그대로
testWidgets('개인 기록: 길이 없이도 등록되고, 갤러리 선택 메뉴가 없다'); // queued, find.text('갤러리에서 선택') 없음
testWidgets('일괄: 길이를 적은 것만 대기로 바뀌고 공통 메모가 붙는다'); // 3장 중 2장 입력 → queued 2, draft 1, caption 공통
testWidgets('묶음 공유 화면에 리그 태그가 없다'); // myJoinedLeaguesProvider 를 리그 1개로 바꿔 끼워도 find.text('리그 태그') 없음
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/catch_box/catch_input_test.dart` → FAIL
- [ ] **Step 3: 구현한다.** 위 목록대로 고친다. 쓰지 않게 된 import(`image_picker`, `app_action_sheet` 등)도 지운다.
- [ ] **Step 4: 통과를 확인한다** — 같은 명령과 `flutter test test/core/services/ test/core/design_system_guard_test.dart` → PASS. `flutter analyze` 새 경고 없음.
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(catch-box): 조과 등록은 보관함을 거치고 앨범 업로드는 없앤다`

---

### Task 9: 촬영 흐름 (저장됨 시트, 바꾸기, 한 장 더, 촬영 위치)

**Files:**
- Create: `lib/features/catch_box/presentation/capture_flow.dart`
- Create: `lib/features/catch_box/presentation/capture_saved_sheet.dart`
- Create: `lib/features/catch_box/presentation/capture_target_sheet.dart`
- Create: `lib/features/catch_box/data/capture_location.dart`
- Modify: `lib/core/services/location_consent_service.dart`: 동의가 확인되거나 새로 동의하면 폰에도 `location_consent.<uid>` 로 적는다.
- Modify: Task 8 에서 고친 두 카메라 버튼을 `startCaptureFlow` 로 바꾼다. `league_detail_screen.dart` 는 `target: CaptureTarget.league(league)` 를, `my_league_screen.dart` 는 `target: const CaptureTarget.personal()` 을 넘긴다.
- Test: `test/features/catch_box/capture_sheets_test.dart`

**Interfaces:**
- Consumes: Task 3, 4, 5, 8
- Produces:
  - `Future<void> startCaptureFlow(BuildContext context, WidgetRef ref, {CaptureTarget? target, bool chooseTarget = false})`
  - `Future<void> openCatchInput(BuildContext context, List<CatchBoxItem> drafts)`: 보관함 화면도 쓴다.
    - 1장 → 리그면 `LeagueCatchScreen`, 개인이면 `personalCatch` 화면
    - 2장 이상 → 개인은 `personalCatchBatch` 화면. 리그는 `LeagueCatchScreen` 을 차례로 열고, 하나를 닫으면 멈춘다.
  - `enum CaptureSheetAction { another, input, done, changeTarget }`
  - `Future<CaptureSheetAction?> showCaptureSavedSheet(BuildContext context, {required CaptureTarget target, required int count})`
  - `Future<CaptureTarget?> showCaptureTargetSheet(BuildContext context, {required List<League> candidates, required CaptureTarget current})`
  - `Future<({double lat, double lng})?> captureLocationIfAllowed({Duration timeLimit = const Duration(seconds: 8)})`
  - `static Future<bool> LocationConsentService.hasAgreedOnDevice(String userId)`
- 흐름:
  1. **대상을 정한다.**
     - `target` 이 있으면 그것을 쓴다.
     - `chooseTarget` 이면 대상 시트를 띄운다.
     - 둘 다 아니면 캐시로 `pickCaptureLeague` 를 부른다. 리그가 없으면 개인 기록으로 한다.
  2. **찍고 보관함에 넣는다.**
     - `takePhoto` → `getAspectRatioForUpload` → `store.add`
     - 개인 기록이면 `captureLocationIfAllowed` 를 **기다리지 않고** 돌린다. 좌표가 오면 `put` 한다.
     - 그다음 저장됨 시트를 띄운다. 카메라를 취소하면 흐름이 끝난다.
  3. **시트 버튼:**
     - `another` → 2번으로 돌아간다.
     - `changeTarget` → 대상 시트를 띄운다. 이번 흐름에서 찍은 `draft` 를 `retarget` 해서 `put` 하고, 시트를 다시 띄운다.
     - `input` → `openCatchInput(이번에 찍은 draft)`
     - `done` → 끝낸다.
  4. **`captureLocationIfAllowed` 는 묻지 않는다.** 폰에 동의 기록이 있고, `Geolocator.checkPermission()` 이 이미 허용일 때만 위치를 잡는다. `getCurrentPosition(timeLimit)` 이 실패하면 `getLastKnownPosition()` 을 쓰고, 그것도 없으면 null 이다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```dart
testWidgets('저장됨 시트: 대상 이름과 버튼을 보여 주고 누른 것을 돌려준다'); // 'T백곡지' → '📷 T백곡지 보관함에 저장됨', '한 장 더' 탭 → another
testWidgets('무게 리그면 "무게 입력", 아니면 "길이 입력"');
testWidgets('대상 시트: 후보 리그와 개인 기록을 보여 주고 고른 것을 돌려준다'); // '개인 기록' 탭 → kind personal
test('hasAgreedOnDevice: 동의가 기록된 계정만 true');
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/catch_box/capture_sheets_test.dart` → FAIL
- [ ] **Step 3: 구현한다.** 시트는 `showAppActionSheet` 나 Material 바텀시트에 공통 위젯을 써서 만든다. await 뒤에는 항상 `context.mounted` 를 확인한다.
- [ ] **Step 4: 통과를 확인한다** — PASS
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(catch-box): 연속 촬영과 대상 바꾸기가 되는 공통 촬영 흐름`

---

### Task 10: 보관함 화면, 라우트, 내 기록의 보관함 버튼

**Files:**
- Create: `lib/features/catch_box/presentation/catch_box_screen.dart`
- Modify: `lib/core/router/app_router.dart`: `AppRoutes.catchBox = '/catch-box'`. `personalCatch` 처럼 셸 밖의 풀스크린 라우트로 둔다.
- Modify: `my_league_screen.dart`: 앨범 버튼이 있던 자리에 보관함 버튼(`LucideIcons.inbox`)을 넣는다. 보관함에 항목이 있으면 전체 개수를 보여 준다(모양은 DESIGN_SYSTEM.md 를 따른다). 이 버튼은 기록 목록을 불러오지 못해도 보인다(지금 하단 버튼처럼 `Positioned` 안에 있다). 그래서 인터넷 없이도 보관함에 갈 수 있다.
- Test: `test/features/catch_box/catch_box_screen_test.dart`

**Interfaces:**
- Consumes: `catchBoxItemsProvider`, `catchBoxStoreProvider`, `catchSubmitRepositoryProvider`(`discardPhoto`), `kickCatchBoxUpload`, `startCaptureFlow`, `openCatchInput`
- Produces: `CatchBoxScreen`, `AppRoutes.catchBox`
- 화면 내용:
  - 맨 위에 안내 `앱을 지우면 올리지 않은 사진도 지워져요` 를 둔다.
  - 항목은 대상별로 묶는다(리그 이름 / `개인 기록`). 묶음 안에서는 찍은 순서대로 둔다.
  - 상태 문구:

    | 상태 | 문구 |
    |---|---|
    | draft | `입력 필요` |
    | queued | `대기` |
    | uploading | `올리는 중` |
    | failed | `실패 · 다시 시도할게요` (시작 전 리그는 `리그 시작 전 · 시작되면 올라가요`) |
    | rejected: leagueClosed·outsideWindow | `리그 마감이 지났어요` |
    | rejected: notParticipant | `참가 승인된 리그가 아니에요` |
    | rejected: duplicatePhoto | `이미 등록된 사진이에요` |
    | rejected: invalidInput | `길이(무게)를 다시 입력해 주세요` |

  - 버튼:
    - 입력 전 묶음: `입력하기` → `openCatchInput`
    - 마감·참가 거절 항목: `개인 기록으로 남기기` → `retarget(personal)` 한 뒤 queued 로 `put` 하고 `kick(force)`
    - invalidInput 항목: `입력` → draft 로 되돌리고 입력 화면을 연다.
    - 모든 항목: 삭제. 확인을 받은 뒤 `store.remove` 한다. `uploadedImageUrl` 이 있으면 `discardPhoto` 도 부른다.
  - 아래쪽 버튼: `촬영하기`(`startCaptureFlow(chooseTarget: true)`), `지금 올리기`(`kick(force: true)`)
  - 항목이 없으면 `EmptyState` 를 보여 준다.

- [ ] **Step 1: 실패하는 테스트를 쓴다** (`catchBoxItemsProvider` 를 정해 둔 목록으로 바꿔 끼우고, 저장소는 temp 폴더를 쓴다)

```dart
testWidgets('안내 문구와 대상별 묶음을 보여 준다'); // '앱을 지우면 올리지 않은 사진도 지워져요', 'T백곡지', '개인 기록'
testWidgets('마감 거절 항목은 "개인 기록으로 남기기"로 개인 기록 대기가 된다'); // 저장소: kind personal, leagueId null, status queued, rejectReason null
testWidgets('입력 전 항목은 "입력 필요", 실패 항목은 실패 문구');
testWidgets('비어 있으면 빈 상태');
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/catch_box/catch_box_screen_test.dart` → FAIL
- [ ] **Step 3: 구현한다**
- [ ] **Step 4: 통과를 확인한다** — PASS. `flutter test test/core/design_system_guard_test.dart` 도 PASS.
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(catch-box): 보관함 화면 (대기·다시 시도·개인 기록으로 옮기기)`

---

### Task 11: 리그 종료 알림

**Files:**
- Modify: `pubspec.yaml`: `timezone: ^0.11.2` 추가
- Modify: `android/app/src/main/AndroidManifest.xml`
  - `<application>` 안에 receiver 두 개를 넣는다: `com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver`, `ScheduledNotificationBootReceiver`(BOOT_COMPLETED, MY_PACKAGE_REPLACED, QUICKBOOT_POWERON 인텐트 필터)
  - 권한 `RECEIVE_BOOT_COMPLETED` 를 넣는다.
- Create: `lib/features/catch_box/data/league_end_reminder.dart`
- Test: `test/features/catch_box/league_end_reminder_test.dart`

**Interfaces:**
- Consumes: `CatchBoxItem` (Task 4)
- Produces:
  - `@immutable class LeagueReminder { String leagueId; String title; DateTime endTime; int count; }`
  - `List<LeagueReminder> remindersFor(List<CatchBoxItem> items, DateTime now)`: 리그 항목 중 `isPending`(입력 전 포함)인 것을 리그별로 센다. 종료 시각이 지난 리그는 뺀다.
  - `int reminderNotificationId(String leagueId)`: UUID 의 하이픈을 뺀 앞 7자리를 16진수로 읽는다.
  - `String reminderBody(int count)`: Global Constraints 의 문구
  - `class LeagueEndReminderScheduler { Future<void> sync(List<LeagueReminder> reminders); }`
    - 플러그인을 한 번 초기화한다(Android `@mipmap/ic_launcher`, Darwin 은 권한 요청 없이). 권한은 FCM 이 이미 묻는다.
    - 채널은 `catch_box_reminder` / `조과 업로드 알림` 이다.
    - 알림마다 `zonedSchedule(id:, title: 리그 이름, body:, scheduledDate: tz.TZDateTime.from(endTime, tz.UTC), androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle)` 로 예약한다.
    - 지난번에 예약했지만 이번 목록에 없는 id 는 취소한다. 예약한 id 목록은 prefs `catch_box.reminder_ids` 에 둔다.
    - 탭 콜백은 넘기지 않는다. 탭하면 앱이 열리고, 앱이 열리면 업로드가 돈다.
    - 이 플러그인은 `push_service.dart` 와 같은 싱글턴이다. 그쪽은 이제 로컬 알림을 띄우지 않으므로(`push_service.dart:24-28`) 여기서 다시 초기화해도 영향이 없다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```dart
test('리그별로 못 올린 것(입력 전 포함)을 센다'); // 리그 A: draft 1 + queued 1 → count 2
test('거절된 것·개인 기록·종료 시각이 지난 리그는 뺀다');
test('reminderNotificationId: 같은 리그면 같은 값, 다른 리그면 다른 값, 양수');
test('reminderBody(2) == "올리지 못한 조과 2건이 있어요. 1시간 안에 인터넷 되는 곳에서 낚스타를 열어주세요"');
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/catch_box/league_end_reminder_test.dart` → FAIL
- [ ] **Step 3: 구현한다.** `flutter pub get` 을 하고, `tzdata.initializeTimeZones()`(`package:timezone/data/latest.dart`)를 한 번 부른다.
- [ ] **Step 4: 통과를 확인한다** — PASS
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(catch-box): 못 올린 리그 조과가 있으면 종료 시각에 폰 알림`

---

### Task 12: 메인 화면 연결 (길게 누르기, 처음 안내, 업로드 실행, 결과 안내, 알림 동기화)

**Files:**
- Modify: `lib/core/presentation/widgets/app_bottom_nav.dart`: `final VoidCallback? onCenterLongPress;` 를 더하고 가운데 `AppTappable` 의 `onLongPress` 에 연결한다.
- Create: `lib/core/presentation/widgets/long_press_hint.dart`: MainScreen 전용 말풍선 `길게 누르면 바로 촬영`, 그리고 `Future<bool> takeLongPressHintTurn()`
- Modify: `lib/core/presentation/screens/main_screen.dart`
- Test: `test/core/presentation/app_bottom_nav_test.dart`(추가), `test/core/presentation/long_press_hint_test.dart`

**Interfaces:**
- Consumes: `startCaptureFlow`, `catchBoxUploaderProvider`, `kickCatchBoxUpload`, `catchBoxItemsProvider`, `LeagueEndReminderScheduler`, `remindersFor`
- Produces:
  - `AppBottomNav(onCenterLongPress:)`
  - `takeLongPressHintTurn()`: prefs `catch_box.long_press_hint_seen` 가 없을 때 한 번만 true 를 주고, 바로 기록한다.
- MainScreen 동작:
  - **길게 누르기**
    - 조건: `currentUserProvider` 가 있고, `AuthRepository.cachedAccountStatus?.profileCompleted ?? true` 일 때만 동작한다.
    - 동작: `HapticFeedback.mediumImpact()` 를 주고 `startCaptureFlow(context, ref)` 를 부른다.
    - 말풍선이 떠 있으면 닫는다.
  - **처음 안내**
    - `takeLongPressHintTurn()` 이 true 면 가운데 버튼 위에 말풍선을 띄운다.
    - 탭하거나 길게 누르면 사라진다.
  - **업로드 실행**
    - 복구가 끝난 뒤 한 번, `resumed` 때마다 `kickCatchBoxUpload` 를 부른다. 보관함이 비어 있으면 서버를 부르지 않으므로 resumed 에서 무거운 호출을 하지 않는다는 규칙을 지킨다.
    - 실행이 끝나면 `nextRetryIn` 으로 타이머를 하나만 건다.
  - **결과 안내** (`uploader.results` 를 구독하고 dispose 때 해제한다)
    - `uploaded > 0` → `AppSnackBar.success('조과 {n}건을 올렸어요 🎣')`
      - 그리고 무효화한다: 올린 리그마다 `leagueRankingProvider`·`leagueDetailProvider`·`leagueUserPostsProvider(리그, 나)`, 그리고 `feedPostsProvider`·`myPostsProvider`·`myPersonalRecordsProvider`, `invalidateScoreCaches(ref)`
    - `rejected > 0` → `AppSnackBar.warning('올리지 못한 조과가 있어요. 보관함을 확인해 주세요')`
  - **알림 동기화**: MainScreen 상태가 `final _reminders = LeagueEndReminderScheduler();` 를 하나 갖는다. `ref.listen(catchBoxItemsProvider, …)` 에서 `_reminders.sync(remindersFor(items, DateTime.now()))` 를 부른다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```dart
testWidgets('중앙 버튼을 길게 누르면 onCenterLongPress, onCenterTap 은 안 불린다'); // tester.longPress(find.byKey(Key('bottom-nav-center')))
testWidgets('길게 누르기 콜백이 없어도 탭은 그대로 된다');
test('takeLongPressHintTurn: 처음 true, 두 번째 false'); // SharedPreferences.setMockInitialValues({})
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/core/presentation/` → FAIL
- [ ] **Step 3: 구현한다.** 말풍선은 가드 규칙을 지킨다: 토큰만 쓰고, `Border.all`·`GestureDetector` 는 쓰지 않는다.
- [ ] **Step 4: 통과를 확인한다** — `flutter test test/core/` → PASS. 가드 테스트도 PASS.
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(shell): 가운데 버튼 길게 누르면 바로 촬영 + 자동 업로드 시점`

---

### Task 13: 워터마크 그리기

**Files:**
- Create: `lib/core/watermark/watermark_spec.dart`
- Create: `lib/core/watermark/catch_watermark.dart`
- Test: `test/core/watermark/watermark_spec_test.dart`, `test/core/watermark/catch_watermark_test.dart`

**Interfaces:**
- Produces:
  - `@immutable class WatermarkSpec { String? number; String? unit; bool verified; String meta; }`
  - `WatermarkSpec watermarkSpecFor({double? length, double? weight, required bool weightRule, bool? captureVerified, DateTime? capturedAt, required DateTime createdAt, String? leagueTitle})`
    - number:
      - 무게 규칙이면 weight 를 `NumberFormat('0')` 으로 쓰고 unit 은 `g`
      - 아니면 length 를 `NumberFormat('0.#')` 으로 쓰고 unit 은 `cm`
      - 값이 null 이면 number 도 null. 숫자 블록을 그리지 않는다.
    - verified: `captureVerified == true` 일 때만 true
    - meta: `'${leagueTitle ?? '개인 기록'} · ${DateFormat('yyyy.MM.dd HH:mm').format((capturedAt ?? createdAt).toLocal())}'`
  - `class WatermarkLayout`: `factory WatermarkLayout.forWidth(double w)`. 필드는 모두 `double` 이고, 사진 폭 W 에 아래 비율을 곱한 값이다(시안 `watermark-final-slim-b` 그대로).

    | 필드 | 항목 | 비율 (× W) |
    |---|---|---|
    | `padTop` | 띠 위 여백 | .08 |
    | `padSide` | 띠 옆 여백 | .04 |
    | `padBottom` | 띠 아래 여백 | .034 |
    | `gap` | 블록 사이 간격 | .026 |
    | `numberSize` | 숫자 글자 | .08 |
    | `unitSize`, `unitGap` | 단위 글자, 숫자와의 간격 | .04, .005 |
    | `pillSize`, `pillPadV`, `pillPadH` | 인증 알약 글자, 안쪽 여백 세로·가로 | .025, .005, .018 |
    | `metaSize`, `metaGap` | 아래 줄(meta) 글자(불투명도 .88), 위 간격 | .028, .009 |
    | `logoWidth`, `logoHeight` | 로고 폭, 높이(비율 487.98 : 124.59) | .17, .17 × 124.59 / 487.98 |
    | `urlSize`, `urlGap` | `nakstar.app` 글자(불투명도 .75, 자간 .02em), 위 간격 | .023, .008 |

  - `Future<ui.Image> drawCatchWatermark(ui.Image photo, WatermarkSpec spec)`
  - `Future<Uint8List> renderCatchWatermark(Uint8List photoBytes, WatermarkSpec spec)`: 디코드 → 그리기 → PNG → `FlutterImageCompress.compressWithList(quality: 92, format: CompressFormat.jpeg, minWidth: w, minHeight: h)`
- 그리기 규칙:
  - 띠 높이는 위 여백 + 가장 높은 블록 + 아래 여백이다. 블록들은 아래쪽 끝을 맞춘다.
  - 그라데이션은 아래에서 위로 `AppColors.bg` 를 알파 .74(0) → .38(55%) → 0(100%) 로 칠한다.
  - 글자는 `AppTextStyles.body.copyWith(fontSize: …, fontWeight: FontWeight.w700, color: AppColors.textPrimary, height: 1)` 로 쓴다.
  - 인증 알약은 verified 일 때만 그린다. 배경은 `AppColors.accent`, 글자는 `AppColors.onAccent`, 모서리는 완전히 둥글다.
  - 로고는 `assets/images/nakstar.svg` 를 `vg.loadPicture(SvgAssetLoader(…))` 로 읽는다. `ColorFilter.mode(AppColors.textPrimary, BlendMode.srcIn)` 으로 흰색을 입혀 그린다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```dart
test('확인된 리그 조과'); // length 48.5 → number '48.5', unit 'cm', verified true, meta 'T백곡지 · 2026.12.14 06:32'(capturedAt 기준)
test('확인 안 됨 → 인증 표시 없음, 촬영 시각은 폰 기록'); // captureVerified false → verified false, meta 는 capturedAt
test('예전 글 → 인증 표시 없음, 등록 시각'); // capturedAt null → createdAt
test('무게 리그 → g'); // weight 1250 → '1250', 'g'
test('개인 기록 → "개인 기록 · …", 길이 없으면 숫자 없음'); // leagueTitle null, length null → number null
test('48.0 → "48"');
test('forWidth(1000): numberSize 80, logoWidth 170, padTop 80, padBottom 34');
testWidgets('그리면 크기는 그대로, 위쪽은 그대로, 아래 가장자리는 어두워진다'); // runAsync: 흰 400×300 → 같은 크기, (200,10) 흰색 그대로, (2,298) R < 100
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/core/watermark/` → FAIL
- [ ] **Step 3: 구현한다**
- [ ] **Step 4: 통과를 확인한다** — PASS
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(watermark): 슬림 B 조과 워터마크 그리기`

---

### Task 14: 워터마크 연결 (사진 저장 버튼, 업로드 후 갤러리 사본, 설정 스위치)

**Files:**
- Modify: `lib/core/utils/image_downloader.dart`
  - 시그니처를 `downloadImageToGallery(String imageUrl, {required WatermarkSpec watermark})` 로 바꾼다.
  - 바이트를 받아 → `renderCatchWatermark` → 임시 파일 → `Gal.putImage` 순서로 저장한다(지금처럼 임시 파일을 쓴다).
- Modify: `lib/features/league/presentation/screens/league_participant_detail_screen.dart:299`: spec 은 리그 이름(`leagueDetailProvider(leagueId)`), `rule == '무게'`, 글의 촬영 칼럼으로 만든다.
- Modify: `lib/features/my_league/presentation/screens/personal_record_detail_screen.dart:138`: 개인 기록용 spec 으로 저장한다.
- Create: `lib/features/catch_box/data/gallery_copy.dart`
- Modify: `lib/features/catch_box/data/catch_box_providers.dart`: `gallery: WatermarkGalleryCopier(...)`
- Modify: `lib/features/catch_box/presentation/catch_box_screen.dart`: 맨 위에 `AppListRow(label: '갤러리에 사본 저장', subtitle: '올린 조과 사진을 워터마크와 함께 갤러리에 저장해요', trailing: Switch)`
- Test: `test/features/catch_box/gallery_copy_test.dart`

**Interfaces:**
- Consumes: Task 13, `GalleryCopier` (Task 7)
- Produces:
  - `class GalleryCopySetting`
    - `const GalleryCopySetting()`
    - `Future<bool> isEnabled()`: 기본값 true, 키 `catch_box.gallery_copy`
    - `Future<void> setEnabled(bool v)`
  - `class WatermarkGalleryCopier implements GalleryCopier`
    - 생성자: `WatermarkGalleryCopier({GalleryCopySetting setting, Future<bool> Function() hasAccess, Future<bool> Function() requestAccess, Future<void> Function(String path) putImage, Future<Uint8List> Function(Uint8List, WatermarkSpec) render})`. 기본값은 `Gal` 과 `renderCatchWatermark` 다.
    - 설정이 꺼져 있으면 아무것도 하지 않는다.
    - 권한이 없으면 한 번 요청한다. 거절하면 설정을 끄고 저장하지 않는다.
    - 저장할 때 spec 은 `watermarkSpecFor(length/weight: 항목, weightRule: item.target.isWeightRule, captureVerified/capturedAt: accepted, createdAt: accepted.capturedAt, leagueTitle: 리그면 item.leagueTitle)` 로 만든다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```dart
test('설정 기본값은 켜짐');
test('꺼져 있으면 아무것도 하지 않는다'); // putImage 0번, hasAccess 0번
test('권한을 거절하면 설정이 꺼지고 저장하지 않는다'); // requestAccess false → isEnabled false, putImage 0번
test('켜져 있고 권한이 있으면 워터마크 사본을 한 번 저장한다'); // render 1번(spec.verified == accepted.captureVerified), putImage 1번
```

- [ ] **Step 2: 실패를 확인한다** — `flutter test test/features/catch_box/gallery_copy_test.dart` → FAIL
- [ ] **Step 3: 구현한다**
- [ ] **Step 4: 통과를 확인한다** — `flutter test` 전체 → PASS. `flutter analyze` 새 경고 없음.
- [ ] **Step 5: 커밋한다** (허락 시) — `feat(watermark): 사진 저장과 업로드 후 갤러리 사본에 워터마크`

---

### Task 15: 출시 마지막 단계 — 구버전 조과 등록 차단

**이 마이그레이션은 두 스토어 모두에 새 버전이 나온 뒤, 사용자가 "켜자"고 할 때만 prod 에 적용한다.** 파일과 테스트는 미리 만들어 둔다.

**Files:**
- Create: `supabase/migrations/<타임스탬프>_block_legacy_catch_insert.sql` (`supabase migration new block_legacy_catch_insert`)
- Create: `supabase/tests/block_legacy_catch_insert_test.sql`

**Interfaces:**
- Produces:
  - 함수 `public.block_legacy_catch_insert()`: SECURITY INVOKER, 트리거 함수
  - 트리거 `posts_block_legacy_catch_insert BEFORE INSERT ON public.posts`: 이름 순으로 `posts_enforce_initial_review_status` 보다 먼저 돈다.
  - 동작: `(league_id IS NOT NULL OR is_personal_record)` 이고 privileged(Task 1 과 같은 판별)가 아니면 `RAISE EXCEPTION '새 버전으로 업데이트해야 조과를 올릴 수 있어요.'`
  - 구버전 앱의 `serverMessage`(`load_error_text.dart:121`)가 이 문장을 그대로 보여 준다. 오류 코드가 42501 이 아니어서 정지 계정으로 오인해 로그아웃시키지도 않는다(`banned_error_handler.dart:10`).
  - 묶음 공유의 리그 태그(`leagueId` 가 있는 직접 INSERT)도 함께 막힌다. 새 버전은 Task 8 에서 태그를 없앴으므로 영향이 없다.

- [ ] **Step 1: 실패하는 테스트를 쓴다.** 픽스처는 Task 1 테스트의 a2·b1 부분만 그대로 가져온다.
  - authenticated 로 리그 조과를 직접 INSERT 하면 → 그 한국어 문장으로 실패한다(`sqlerrm = '새 버전으로 업데이트해야 조과를 올릴 수 있어요.'`).
  - 개인 기록을 직접 INSERT 해도 → 같은 문장으로 실패한다.
  - 일반 피드 글(league_id null, 개인 아님)은 → 성공한다.
  - `submit_catch` 는 → 여전히 `created` 를 반환한다.
  - 다 통과하면 `\echo PASS block_legacy_catch_insert`
- [ ] **Step 2: 실패를 확인한다** — Task 1 Step 2 와 같은 명령으로 이 파일을 돌린다 → `FAIL` (차단이 없음)
- [ ] **Step 3: 마이그레이션을 쓴다.** 머리 주석에 아래 위험을 적는다.
  - 구버전은 사진을 올린 뒤, 글을 저장하기 **전에** 폰의 사진을 지운다(`feed_repository.dart:625`).
  - 그래서 차단을 켠 뒤 구버전으로 찍은 사진은 등록에 실패하면서 사라진다.
  - 따라서 공지에서 "업데이트한 뒤에 찍기"를 강조하고, 켜는 시점은 사용자가 정한다.
- [ ] **Step 4: 드라이런한다** — Task 1 Step 4 와 같은 방식(마이그레이션 + 이 테스트, `begin … rollback`) → `PASS block_legacy_catch_insert`
- [ ] **Step 5: 커밋한다** (허락 시). **prod 적용은 이 단계에서 하지 않는다.** 출시 순서 3번에서 사용자 확인을 받은 뒤 Task 1 Step 5 방식으로 적용하고 테스트를 다시 돌린다.

---

## 출시 순서 (스펙 §9)

1. **서버** — Task 1 을 prod 에 적용한다. 구버전 앱에는 영향이 없다.
2. **앱 새 버전 출시**
   - 출시는 사용자가 요청할 때 한다. CLAUDE.md 버전 규칙에 따라 `1.0.8+62` → `1.0.9+63` 으로 올리고, 안드로이드와 iOS 를 같이 낸다.
   - 공지 문구: "앞으로 조과는 낚스타 카메라로 찍은 사진만 올릴 수 있어요. 인터넷이 없어도 찍어 두면 나중에 자동으로 올라가요."
3. **두 스토어에 모두 나온 뒤** — 사용자 확인을 받고 Task 15 마이그레이션을 적용한다.

## 출시 전 실기기 점검 (스펙 §12)

빌드와 설치는 사용자가 요청할 때 한다. 두 플랫폼에서 각각 확인한다.

1. **스톱워치:** 찍고 → 화면을 30분 끄고 → 올린다. 심사 탭이나 내 기록의 촬영 시각이 실제 찍은 시각과 1분 안으로 같고, 인증 표시가 붙어야 한다. Task 3 네이티브 코드를 여기서 함께 확인한다.
2. **오프라인 시작:** 비행기 모드에서 앱을 완전히 껐다 켠다. 몇 초 안에 메인 화면에 들어가고, 가운데 버튼을 길게 눌러 촬영까지 갈 수 있어야 한다.
3. **오프라인 촬영 저장과 알림:** 비행기 모드에서 길게 눌러 찍은 사진이 진행 중인 리그 보관함에 들어가야 한다. 진행 중인 리그가 없으면 개인 기록 보관함에 들어가야 한다. 리그 종료 시각이 되면 알림이 떠야 한다.
4. **안드로이드 복구:** 개발자 옵션 "활동 유지 안 함"을 켜고 카메라로 찍는다. 앱이 다시 켜진 뒤 사진이 보관함에 있어야 한다(인터넷 없이).
5. **중복 방지:** 사진이 올라간 직후, 글이 저장되기 전에 비행기 모드를 켠다. 나중에 다시 올렸을 때 글이 정확히 한 건이어야 한다.
6. **시계 조작:**
   - 찍은 뒤, 올리기 **전에** 폰 시계를 1시간 뒤로 돌린다 → 리그 조과는 보류로 들어가고 인증 표시가 없어야 한다.
   - 시계를 바꾼 **상태로** 찍고 그대로 올린다 → 서버가 실제 시각으로 계산해야 한다. 리그 시간 밖이면 거절돼야 한다.
7. **워터마크 범위:** 갤러리 사본과 사진 저장에는 워터마크가 있고, 앱 피드와 서버 원본에는 없어야 한다.
8. **구버전:** 차단 전에는 구버전으로 리그 조과를 올려도 지금처럼 돼야 한다. 차단 후에는 업데이트 안내 문장이 떠야 한다.
