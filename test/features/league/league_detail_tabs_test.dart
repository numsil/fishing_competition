import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/data/league_detail_tabs.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';

League _league({
  bool isBlind = false,
  String status = 'in_progress',
  DateTime? end,
}) =>
    League(
      id: 'L1',
      hostId: 'h',
      title: '테스트',
      location: '백곡지',
      startTime: DateTime(2026, 12, 22, 10),
      endTime: end ?? DateTime(2026, 12, 22, 14),
      status: status,
      isBlind: isBlind,
      createdAt: DateTime(2026, 12, 1),
    );

void main() {
  group('canSeeParticipantList — 모집중 명단을 누가 보는가', () {
    test('신청하지 않은 사람은 못 본다', () {
      expect(canSeeParticipantList(myStatus: null, isHost: false), isFalse);
    });

    test('승인 대기도 볼 수 있다', () {
      // 자기가 들어갈 리그에 누가 있는지 보고 취소를 판단할 수 있어야 한다.
      expect(canSeeParticipantList(myStatus: 'pending', isHost: false), isTrue);
    });

    test('참가 완료는 볼 수 있다', () {
      expect(canSeeParticipantList(myStatus: 'approved', isHost: false), isTrue);
    });

    test('거절·강퇴된 사람은 못 본다', () {
      expect(canSeeParticipantList(myStatus: 'rejected', isHost: false), isFalse);
    });

    test('호스트는 신청 여부와 무관하게 본다', () {
      expect(canSeeParticipantList(myStatus: null, isHost: true), isTrue);
    });
  });

  group('leagueDetailTabs — 탭 구성', () {
    test('모집중 + 미신청이면 탭이 없다 (대회 정보 한 장)', () {
      expect(
        leagueDetailTabs(
            status: 'recruiting',
            isTeamMode: false,
            isHost: false,
            myStatus: null),
        isEmpty,
      );
    });

    test('모집중 + 개인전 참가자는 참가자/대회 정보', () {
      expect(
        leagueDetailTabs(
            status: 'recruiting',
            isTeamMode: false,
            isHost: false,
            myStatus: 'approved'),
        [LeagueDetailTab.participants, LeagueDetailTab.info],
      );
    });

    test('모집중 + 팀전 참가자는 팀/참가자/대회 정보', () {
      expect(
        leagueDetailTabs(
            status: 'recruiting',
            isTeamMode: true,
            isHost: false,
            myStatus: 'approved'),
        [
          LeagueDetailTab.team,
          LeagueDetailTab.participants,
          LeagueDetailTab.info
        ],
      );
    });

    test('모집중에는 호스트에게도 심사 탭을 주지 않는다', () {
      // 심사할 조과가 존재할 수 없다.
      expect(
        leagueDetailTabs(
            status: 'recruiting',
            isTeamMode: false,
            isHost: true,
            myStatus: null),
        [LeagueDetailTab.participants, LeagueDetailTab.info],
      );
    });

    test('진행중은 신청 여부와 무관하게 탭이 나온다 (기존 동작)', () {
      // 모집중 게이트를 진행중에 흘리면 리그가 시작된 뒤 구경하던 사람의
      // 화면에서 순위 탭이 사라진다.
      expect(
        leagueDetailTabs(
            status: 'in_progress',
            isTeamMode: false,
            isHost: false,
            myStatus: null),
        [LeagueDetailTab.participants, LeagueDetailTab.info],
      );
    });

    test('진행중 + 호스트는 심사 탭이 붙는다 (기존 동작)', () {
      expect(
        leagueDetailTabs(
            status: 'in_progress',
            isTeamMode: true,
            isHost: true,
            myStatus: 'approved'),
        [
          LeagueDetailTab.team,
          LeagueDetailTab.participants,
          LeagueDetailTab.review,
          LeagueDetailTab.info
        ],
      );
    });

    test('종료된 리그에는 호스트도 심사 탭이 없다 (기존 동작)', () {
      expect(
        leagueDetailTabs(
            status: 'completed',
            isTeamMode: false,
            isHost: true,
            myStatus: 'approved'),
        [LeagueDetailTab.participants, LeagueDetailTab.info],
      );
    });

    test('알 수 없는 상태는 탭을 만들지 않는다', () {
      expect(
        leagueDetailTabs(
            status: 'cancelled',
            isTeamMode: true,
            isHost: true,
            myStatus: 'approved'),
        isEmpty,
      );
    });
  });

  group('leagueDetailTabLabel — 상태에 따라 이름이 바뀐다', () {
    test('모집중에는 순위가 아니라 참가자·팀이다', () {
      // 조과가 0인 명단에 "실시간 순위" 라고 붙이면 1등이 없는 1등이 생긴다.
      expect(
          leagueDetailTabLabel(LeagueDetailTab.participants, 'recruiting'),
          '참가자');
      expect(leagueDetailTabLabel(LeagueDetailTab.team, 'recruiting'), '팀');
    });

    test('진행중은 실시간 순위, 종료는 최종 순위', () {
      expect(
          leagueDetailTabLabel(LeagueDetailTab.participants, 'in_progress'),
          '실시간 순위');
      expect(
          leagueDetailTabLabel(LeagueDetailTab.participants, 'completed'),
          '최종 순위');
      expect(
          leagueDetailTabLabel(LeagueDetailTab.team, 'in_progress'), '팀 순위');
    });

    test('취소된 대회는 실시간도 최종도 아니다', () {
      // 취소된 대회에 "실시간 순위" 는 거짓이다 — 돌아가는 게 없다.
      // "최종 순위" 도 거짓이다 — 끝까지 가지 않았으니 확정된 결과가 없다.
      // 취소 전에 올린 조과는 남아 있으므로 명단 자체는 보여준다.
      expect(
          leagueDetailTabLabel(LeagueDetailTab.participants, 'canceled'),
          '순위');
      expect(leagueDetailTabLabel(LeagueDetailTab.team, 'canceled'), '팀 순위');
    });

    test('심사·대회 정보는 상태와 무관하다', () {
      expect(leagueDetailTabLabel(LeagueDetailTab.review, 'in_progress'), '심사');
      expect(leagueDetailTabLabel(LeagueDetailTab.info, 'recruiting'), '대회 정보');
    });
  });

  // 2026-12-22 블라인드 리그: 가려진 동안 개설자·관리자가 아닌 사람에게는 순위 탭 대신
  // '블라인드' 탭 하나. 모집중·끝난 뒤는 지금 그대로.
  group('leagueDetailTabs — 블라인드', () {
    test('진행중 + 가림이면 블라인드/대회 정보 (팀전이어도)', () {
      expect(
        leagueDetailTabs(
            status: 'in_progress',
            isTeamMode: true,
            isHost: false,
            myStatus: 'approved',
            hideResults: true),
        [LeagueDetailTab.blind, LeagueDetailTab.info],
      );
    });

    test('모집중은 가림이어도 지금 그대로', () {
      expect(
        leagueDetailTabs(
            status: 'recruiting',
            isTeamMode: true,
            isHost: false,
            myStatus: 'approved',
            hideResults: true),
        [
          LeagueDetailTab.team,
          LeagueDetailTab.participants,
          LeagueDetailTab.info
        ],
      );
    });

    test('끝나면(결과 공개) 지금 그대로', () {
      expect(
        leagueDetailTabs(
            status: 'completed',
            isTeamMode: true,
            isHost: false,
            myStatus: 'approved',
            hideResults: true),
        [
          LeagueDetailTab.team,
          LeagueDetailTab.participants,
          LeagueDetailTab.info
        ],
      );
    });

    test('탭 이름은 블라인드', () {
      expect(leagueDetailTabLabel(LeagueDetailTab.blind, 'in_progress'), '블라인드');
    });
  });

  group('hidesResultsFor — 누구에게 가리는가', () {
    test('블라인드 진행중: 개설자·관리자는 보고, 나머지는 가린다', () {
      final l = _league(isBlind: true);
      expect(hidesResultsFor(league: l, isHost: true, isAdmin: false), isFalse);
      expect(hidesResultsFor(league: l, isHost: false, isAdmin: true), isFalse);
      expect(hidesResultsFor(league: l, isHost: false, isAdmin: false), isTrue);
    });

    test('블라인드가 아니거나 끝났으면 아무에게도 안 가린다', () {
      expect(
          hidesResultsFor(league: _league(), isHost: false, isAdmin: false),
          isFalse);
      expect(
          hidesResultsFor(
              league: _league(isBlind: true, status: 'completed'),
              isHost: false,
              isAdmin: false),
          isFalse);
    });
  });

  group('showsCatchButton — 하단 조과 버튼을 보일 탭', () {
    test('팀전: 팀 순위·개인 순위에서 보이고 대회 정보에서는 안 보인다', () {
      const tabs = [
        LeagueDetailTab.team,
        LeagueDetailTab.participants,
        LeagueDetailTab.info
      ];
      expect(showsCatchButton(tabs, 0), isTrue);
      expect(showsCatchButton(tabs, 1), isTrue);
      expect(showsCatchButton(tabs, 2), isFalse);
    });

    test('블라인드 탭에서도 보인다', () {
      const tabs = [LeagueDetailTab.blind, LeagueDetailTab.info];
      expect(showsCatchButton(tabs, 0), isTrue);
      expect(showsCatchButton(tabs, 1), isFalse);
    });

    test('호스트의 심사 탭에서는 안 보인다', () {
      const tabs = [
        LeagueDetailTab.participants,
        LeagueDetailTab.review,
        LeagueDetailTab.info
      ];
      expect(showsCatchButton(tabs, 0), isTrue);
      expect(showsCatchButton(tabs, 1), isFalse);
    });

    test('범위를 벗어난 인덱스는 안 보인다(탭이 바뀌는 찰나)', () {
      expect(showsCatchButton(const [LeagueDetailTab.info], 5), isFalse);
      expect(showsCatchButton(const [], 0), isFalse);
    });
  });

  group('catchBarMode — 진행중 리그 하단', () {
    final end = DateTime(2026, 12, 22, 14);

    test('승인된 참가자 + 끝나는 시각 전 → 조과 사진 등록 버튼', () {
      expect(
          catchBarMode(
              league: _league(end: end),
              isApprovedParticipant: true,
              now: end.subtract(const Duration(minutes: 1))),
          CatchBarMode.captureButton);
    });

    test('끝나는 시각이 지나면(그 순간부터) 버튼 대신 한 줄 안내', () {
      expect(
          catchBarMode(
              league: _league(end: end), isApprovedParticipant: true, now: end),
          CatchBarMode.pastEndNotice);
    });

    test('승인 대기·참가 안 함은 아무것도 없다', () {
      expect(
          catchBarMode(
              league: _league(end: end),
              isApprovedParticipant: false,
              now: end.subtract(const Duration(hours: 1))),
          CatchBarMode.none);
    });

    test('모집중·끝난 리그는 아무것도 없다', () {
      for (final s in ['recruiting', 'completed', 'canceled']) {
        expect(
            catchBarMode(
                league: _league(status: s, end: end),
                isApprovedParticipant: true,
                now: end.subtract(const Duration(hours: 1))),
            CatchBarMode.none,
            reason: s);
      }
    });
  });

  group('showsBlindHostNotice — 제목 아래 개설자 안내 띠', () {
    test('블라인드 모집중·진행중: 개설자와 관리자에게만 보인다', () {
      for (final s in ['recruiting', 'in_progress']) {
        final l = _league(isBlind: true, status: s);
        expect(showsBlindHostNotice(league: l, isHost: true, isAdmin: false),
            isTrue,
            reason: '$s 개설자');
        expect(showsBlindHostNotice(league: l, isHost: false, isAdmin: true),
            isTrue,
            reason: '$s 관리자');
        expect(showsBlindHostNotice(league: l, isHost: false, isAdmin: false),
            isFalse,
            reason: '$s 참가자');
      }
    });

    test('끝났거나 블라인드가 아니면 아무에게도 없다', () {
      for (final s in ['completed', 'canceled']) {
        expect(
            showsBlindHostNotice(
                league: _league(isBlind: true, status: s),
                isHost: true,
                isAdmin: true),
            isFalse,
            reason: s);
      }
      expect(
          showsBlindHostNotice(league: _league(), isHost: true, isAdmin: true),
          isFalse);
    });
  });
}
