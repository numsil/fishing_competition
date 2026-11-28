# 진행중 리그 LIVE 바 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 승인된 참가자인 진행중 리그가 있으면 셸 5개 탭 하단바 위에 LIVE 바를 띄우고, 탭하면 그 리그 전체화면 상세로 간다.

**Architecture:** 기존 `myJoinedLeaguesProvider` 결과에서 순수 함수로 LIVE 리그를 고르고, MainScreen 이 바를 하단바 위에 겹쳐 그리며 본문 여백을 늘린다. 갱신은 `league_live_sync` 의 알림 신호(league_start·league_approved)와 앱 resume 무효화로 한다.

**Tech Stack:** Flutter, Riverpod 2 (riverpod_generator), go_router, supabase_flutter.

**Spec:** `docs/superpowers/specs/2026-11-28-live-league-bar-design.md`

## Global Constraints
- 데이터는 `myJoinedLeaguesProvider` 만 사용. 새 쿼리/RPC 금지 (CLAUDE.md 중복 조회 금지).
- 색상 `AppColors`, 글자 `AppTextStyles`, 간격 `AppSpacing` 토큰만. `Color(0xFF…)` 금지.
- resume 에서 무효화하는 것은 `myJoinedLeaguesProvider` 하나(가벼운 단일 쿼리). 순위 RPC 금지.
- 탭 이동 경로: `'${AppRoutes.myLeagueDetail}/<id>'` (셸 밖 전체화면). 가운데 버튼은 그대로.

## Review Focus
- end_time 이 지났는데 status 가 아직 in_progress (호스트가 종료 안 누름) → 바 숨김. Task 1 테스트로 고정.
- 이미 그 리그 상세(`/league/detail/<id>`) 안 → 숨김, 다른 리그 상세면 표시. Task 1 테스트로 고정.
- 진행중 리그가 여럿(데이터상 가능) → 종료 임박 하나만. Task 1 테스트로 고정.
- 바가 뜰 때 본문 마지막 항목이 바에 가리지 않아야 함 → Task 2 에서 여백에 바 높이 포함.
- provider 로딩/에러 중 → 바 없음(에러로 화면 깨지지 않게). Task 2 에서 `valueOrNull`.

---

### Task 1: LIVE 리그 선택 로직

**Files:**
- Create: `lib/core/presentation/widgets/live_league_bar.dart` (순수 함수 2개 + Task 2 위젯)
- Test: `test/core/presentation/live_league_bar_test.dart`

**Interfaces:**
- Produces: `League? pickLiveLeague(List<League> leagues, DateTime now)` — status=='in_progress' 이고 `now.isBefore(endTime)` 인 것 중 endTime 가장 이른 것.
- Produces: `bool hideLiveBarOn(String path, String leagueId)` — path 가 `'${AppRoutes.league}/detail/$leagueId'` 로 시작하면 true.

- [ ] Step 1: 테스트 작성 — `League(id:, hostId:'h', title:, location:'x', startTime:, endTime:, status:, createdAt:)` 헬퍼로:
  - 빈 목록 → null; recruiting 만 → null
  - in_progress + endTime 미래 → 그 리그
  - in_progress + endTime 과거 → null
  - in_progress 2개 → endTime 이른 것
  - `hideLiveBarOn('/league/detail/L1', 'L1')` true, `('/league/detail/L2','L1')` false, `('/feed','L1')` false
- [ ] Step 2: `flutter test test/core/presentation/live_league_bar_test.dart` → 컴파일 실패 확인
- [ ] Step 3: 두 함수 구현
- [ ] Step 4: 테스트 통과 확인

### Task 2: 바 위젯 + MainScreen 배치 + 갱신

**Files:**
- Modify: `lib/core/presentation/widgets/live_league_bar.dart` (위젯 추가)
- Modify: `lib/core/presentation/screens/main_screen.dart`
- Modify: `lib/features/league/data/league_live_sync.dart` + `test/features/league/league_live_sync_test.dart`

**Interfaces:**
- Consumes: Task 1 함수들.
- Produces: `class LiveLeagueBar extends StatelessWidget { const LiveLeagueBar({required League league, required VoidCallback onTap}); static const double height = 44; }`
- Produces: `String? leagueApprovedId(Map<String,dynamic> row)` (type=='league_approved' 의 target_id).

- [ ] Step 1: sync 테스트 추가 — `leagueApprovedId({'type':'league_approved','target_id':'L1'})=='L1'`, league_start/dm → null. 콜백에서 승인 시 `myParticipantStatusProvider(id)`, `isJoinedProvider(id)`, `myJoinedLeaguesProvider` 무효화(`invalidateApprovedLeague(invalidate, id)`, 테스트로 목록 고정).
- [ ] Step 2: 실패 확인 → 구현 → 통과 확인
- [ ] Step 3: `LiveLeagueBar` — 하단바 위 전폭 바, `AppColors.live` 틴트 배경, 빨간 점 + `LIVE` + 리그명(1줄 말줄임) + `조과 등록 ›`. `AppTappable` 로 탭.
- [ ] Step 4: MainScreen
  - `WidgetsBindingObserver` 추가, resumed 시 `ref.invalidate(myJoinedLeaguesProvider)`.
  - build: `final live = pickLiveLeague(ref.watch(myJoinedLeaguesProvider).valueOrNull ?? const [], DateTime.now())`, path 로 `hideLiveBarOn` 이면 null.
  - 본문 `bottom: reservedHeight + (live != null ? LiveLeagueBar.height : 0)`; 바는 `Positioned(bottom: AppBottomNav.reservedHeight(context))`.
  - 탭: `context.push('${AppRoutes.myLeagueDetail}/${live.id}')`.
- [ ] Step 5: `flutter analyze lib/core lib/features/league` 새 error/warning 0, `flutter test test/core test/features/league` 통과
- [ ] Step 6: 커밋 `feat(league): 진행중 리그 LIVE 바`
