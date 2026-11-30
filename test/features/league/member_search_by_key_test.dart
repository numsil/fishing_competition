import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:fishing_competition/features/league/data/team_assign_options.dart';

/// 팀원 추가·이동 시트의 검색은 닉네임과 고유 유저명을 함께 본다.
///
/// 닉네임이 겹치는 참가자가 있으면 `@` 뒤의 고유 이름이 유일한 구분
/// 수단인데, 예전에는 닉네임만 봐서 그걸로 찾을 수 없었다.
LeagueRankEntry p(String userId, {required String name, required String key}) =>
    LeagueRankEntry(
      userId: userId,
      username: name,
      userKey: key,
      totalLength: 0,
      totalCount: 0,
      totalScore: 0,
      bestScore: 0,
      fishType: '배스',
      isLunker: false,
    );

void main() {
  final people = [
    p('u1', name: '홍길동', key: 'gildong'),
    p('u2', name: '홍길동', key: 'hong2'),
    p('u3', name: '빌런', key: 'villain'),
  ];
  // 셋 다 미배정, 이 팀에는 아무도 없다.
  final unassigned = {'u1': null, 'u2': null, 'u3': null};

  List<String> search(String q) => memberAddCandidates(
        participants: people,
        teamIdByUserId: unassigned,
        thisTeamId: 'T1',
        query: q,
      ).map((e) => e.userId).toList();

  group('닉네임으로 찾기 — 기존 동작', () {
    test('동명이인은 둘 다 나온다', () {
      expect(search('홍길동'), ['u1', 'u2']);
    });

    test('일부만 쳐도 맞는다', () {
      expect(search('홍'), ['u1', 'u2']);
    });
  });

  group('고유 유저명으로 찾기 — 새로 되는 것', () {
    test('동명이인을 고유 이름으로 갈라낸다', () {
      expect(search('gildong'), ['u1']);
      expect(search('hong2'), ['u2']);
    });

    test('일부만 쳐도 맞는다', () {
      expect(search('villa'), ['u3']);
    });

    test('대소문자를 가리지 않는다', () {
      expect(search('GILDONG'), ['u1']);
      expect(search('ViLLaIn'), ['u3']);
    });

    test('앞의 @ 는 떼고 본다 — 화면에 @villain 으로 보인다', () {
      expect(search('@villain'), ['u3']);
    });
  });

  group('안 맞으면 빈 결과', () {
    test('없는 이름', () {
      expect(search('없는사람'), isEmpty);
    });

    test('@ 만 쳐도 전부 끌려오지 않는다', () {
      expect(search('@'), isEmpty);
    });
  });

  group('검색어가 없으면 미배정자만 — 기존 규칙 유지', () {
    test('빈 검색어', () {
      expect(search(''), ['u1', 'u2', 'u3']);
    });
  });
}
