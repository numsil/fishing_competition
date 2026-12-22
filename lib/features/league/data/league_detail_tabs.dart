// 리그 상세 화면의 탭 구성 규칙.
//
// 탭 목록과 TabController 길이, TabBarView 의 children 이 서로 어긋나면
// 화면이 즉시 크래시한다. 그래서 세 곳이 **같은 리스트 하나**를 쓰도록
// 여기서 순서까지 정하고, 조건은 이 파일에서만 판단한다.

import 'league_model.dart';

/// 리그 상세의 탭 종류. 리스트의 순서가 화면의 순서다.
///
/// [blind] 는 블라인드 리그가 진행중인 동안 개설자·관리자가 아닌 사람에게
/// 순위 탭(팀 순위·개인 순위) 대신 보이는 탭이다 (2026-12-22).
enum LeagueDetailTab { team, participants, blind, review, info }

/// 모집중인 리그의 참가자 명단을 볼 수 있는가.
///
/// 신청하지 않은 사람에게는 명단을 열지 않는다. 승인 대기는 포함한다 —
/// 자기가 들어갈 리그에 누가 있는지 보고 취소를 판단할 수 있어야 한다.
/// 거절·강퇴(`rejected`)는 신청한 적이 있어도 제외한다.
bool canSeeParticipantList({required String? myStatus, required bool isHost}) =>
    isHost || myStatus == 'pending' || myStatus == 'approved';

/// 이 리그 상세에 띄울 탭. 빈 리스트면 탭 없이 `대회 정보` 한 장만 그린다.
///
/// 진행중·종료된 리그는 지금까지처럼 누구에게나 탭을 준다. 모집중은
/// [canSeeParticipantList] 를 통과한 사람에게만 준다.
///
/// [hideResults] 이면(블라인드 리그, 개설자·관리자 아님 — [hidesResultsFor])
/// 진행중인 동안 순위 탭들 대신 [LeagueDetailTab.blind] 하나를 준다. 서버도
/// 순위를 비워 보내므로 순위 탭을 두면 빈 순위가 보인다.
List<LeagueDetailTab> leagueDetailTabs({
  required String status,
  required bool isTeamMode,
  required bool isHost,
  required String? myStatus,
  bool hideResults = false,
}) {
  if (hideResults && status == 'in_progress') {
    return const [LeagueDetailTab.blind, LeagueDetailTab.info];
  }
  final started = status == 'in_progress' || status == 'completed';
  final preStart = status == 'recruiting' &&
      canSeeParticipantList(myStatus: myStatus, isHost: isHost);
  if (!started && !preStart) return const [];

  return [
    if (isTeamMode) LeagueDetailTab.team,
    LeagueDetailTab.participants,
    // 심사할 조과는 리그가 돌아가는 동안에만 생긴다.
    if (isHost && status == 'in_progress') LeagueDetailTab.review,
    LeagueDetailTab.info,
  ];
}

/// 탭에 붙일 이름. 모집중에는 조과가 0이므로 "순위" 라고 부르지 않는다.
String leagueDetailTabLabel(LeagueDetailTab tab, String status) {
  final preStart = status == 'recruiting';
  switch (tab) {
    case LeagueDetailTab.team:
      return preStart ? '팀' : '팀 순위';
    case LeagueDetailTab.participants:
      if (preStart) return '참가자';
      // 취소된 대회는 '실시간' 도 '최종' 도 아니다. 돌아가는 게 없으니
      // 실시간이 아니고, 끝까지 가지 않았으니 확정된 결과도 없다.
      //
      // **지금 이 줄은 닿지 않는다** — 위 leagueDetailTabs 가 취소된 대회에
      // 빈 목록을 주므로 화면은 탭 없이 `대회 정보` 한 장만 그린다. 엎어진
      // 대회의 순위를 읽을 거리로 내놓지 않기로 한 결정이다. 나중에 탭을
      // 열더라도 이름이 거짓이 되지 않게 남겨 둔다.
      if (status == 'canceled') return '순위';
      return status == 'completed' ? '최종 순위' : '실시간 순위';
    case LeagueDetailTab.blind:
      return '블라인드';
    case LeagueDetailTab.review:
      return '심사';
    case LeagueDetailTab.info:
      return '대회 정보';
  }
}

/// 이 사람에게 남의 조과·순위를 가리는가. 개설자와 관리자는 전부 본다.
///
/// 관리자 여부를 아직 못 받았으면 false 로 넘겨 가린 쪽으로 그린다 — 받으면
/// 다시 그려 순위 탭이 나온다(탭 길이가 달라도 컨트롤러를 갈아 끼운다).
bool hidesResultsFor({
  required League league,
  required bool isHost,
  required bool isAdmin,
}) =>
    league.resultsHidden && !isHost && !isAdmin;

/// 제목 아래에 '블라인드 리그 · 참가자에게는 순위가 안 보여요' 띠를 다는가.
///
/// 개설자·관리자는 블라인드 리그에서도 순위가 그대로 보인다. 띠가 없으면
/// 참가자도 같은 화면을 보고 있다고 착각한다. 끝난 리그는 이미 모두에게
/// 공개됐으므로 달지 않는다.
bool showsBlindHostNotice({
  required League league,
  required bool isHost,
  required bool isAdmin,
}) =>
    league.isBlind &&
    (league.status == 'recruiting' || league.status == 'in_progress') &&
    (isHost || isAdmin);

/// 하단 '조과 사진 등록' 버튼을 보일 탭인가 — 순위 탭과 블라인드 탭.
///
/// 예전에는 인덱스로 셌다(팀전이면 0·1). 블라인드 탭이 생기며 탭 목록으로
/// 판단한다. 탭이 바뀌는 찰나 인덱스가 목록 밖이면 숨긴다.
bool showsCatchButton(List<LeagueDetailTab> tabs, int index) {
  if (index < 0 || index >= tabs.length) return false;
  return switch (tabs[index]) {
    LeagueDetailTab.team ||
    LeagueDetailTab.participants ||
    LeagueDetailTab.blind =>
      true,
    LeagueDetailTab.review || LeagueDetailTab.info => false,
  };
}

/// 진행중 리그 상세 하단에 무엇을 그리는가.
enum CatchBarMode { none, captureButton, pastEndNotice }

/// 승인된 참가자에게, 끝나는 시각 전에는 '조과 사진 등록' 버튼, 지나면 버튼
/// 대신 한 줄 안내(보관함 사진은 자동 종료 전까지 올릴 수 있다). 끝나는 시각
/// 뒤에 찍은 사진은 서버가 받지 않으므로 버튼을 두면 헛걸음이 된다.
CatchBarMode catchBarMode({
  required League league,
  required bool isApprovedParticipant,
  required DateTime now,
}) {
  if (league.status != 'in_progress' || !isApprovedParticipant) {
    return CatchBarMode.none;
  }
  return league.isPastEndTime(now)
      ? CatchBarMode.pastEndNotice
      : CatchBarMode.captureButton;
}
