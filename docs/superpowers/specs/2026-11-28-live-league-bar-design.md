# 진행중 리그 LIVE 바 — 설계 (짧은 설계)

## 왜
2026-11-28 백곡지 미니게임에서 참가자들이 리그 조과 등록 화면을 못 찾아
개인 기록으로 올리거나(황선종 47cm) 엉뚱한 버튼을 눌렀다. 리그 진행 중에는
어느 탭에서든 "지금 참가 중인 리그"로 한 번에 가야 한다.

## 목표 / 비목표
- 목표: 내가 **승인된 참가자**인 진행중 리그가 있으면 5개 탭 어디서든
  하단바 위 `● LIVE · 리그명 · 조과 등록 ›` 바 → 탭하면 그 리그 상세(전체화면,
  순위 탭 = 조과 등록 버튼 있는 탭).
- 비목표: 새 촬영 화면, 가운데 버튼 변경(호스트가 자기 리그에 못 들어가게 됨 — 사용자 지적).
- 안티골: 참가자 아닌 호스트·승인 대기자에게 뜨는 것, 끝난 리그에 계속 남는 것, egress 증가.

## 접근
1. **(채택)** 기존 `myJoinedLeaguesProvider`(approved, recruiting+in_progress, 1쿼리) 재사용,
   클라에서 in_progress 하나 고름. 시작 신호는 7번 `league_live_sync` 가 이미 무효화.
2. 전용 RPC/쿼리 신설 — 같은 데이터를 두 번 조회(중복 조회 금지 규칙 위반), 기각.
3. 가운데 버튼을 LIVE 로 교체 — 호스트 진입 문제로 사용자가 기각.

## 동작
- 표시: 셸 5개 탭. 진행중 + `end_time` 미경과 리그가 있을 때. 같은 시간 2개 참가는
  불가하므로 첫 번째(종료 임박 순) 하나만.
- 숨김: 현재 경로가 그 리그 상세(`/league/detail/<id>`)일 때.
- 탭: `context.push('/my-league/detail/<id>')` (셸 밖 전체화면 상세).
- 갱신: league_start(7번) + **league_approved 알림**에도 myJoinedLeagues 무효화,
  앱 resume 시 myJoinedLeagues 무효화(가벼운 단일 쿼리).
- 레이아웃: MainScreen 본문 하단 여백 = 하단바 높이 + (바 표시 시) 바 높이.

## 빌더 재량
- 바 시각 디테일(AppColors.live 계열 틴트, AppTextStyles 토큰). 화면 전용 위젯이라
  `lib/core/presentation/widgets/live_league_bar.dart` 에 둠(core/widgets 통합 위젯 아님).
