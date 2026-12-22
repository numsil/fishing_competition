import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/deep_link/deep_link_service.dart';

void main() {
  group('routeFromNotification', () {
    const uuid = '11111111-1111-1111-1111-111111111111';

    test('comment → /post/{id}', () {
      expect(routeFromNotification('comment', uuid), '/post/$uuid');
    });
    test('dm → /dm', () {
      expect(routeFromNotification('dm', uuid), '/dm');
    });
    test('follow → /user/{actor}', () {
      expect(routeFromNotification('follow', uuid, actorId: uuid), '/user/$uuid');
    });
    test('unknown → null', () {
      expect(routeFromNotification('bogus', uuid), isNull);
    });

    // 리그 알림 3종은 모두 리그 상세로 간다. target_id = league_id.
    test('league_invite → /league/detail/{id}', () {
      expect(routeFromNotification('league_invite', uuid),
          '/league/detail/$uuid');
    });
    test('league_start → /league/detail/{id}', () {
      expect(routeFromNotification('league_start', uuid),
          '/league/detail/$uuid');
    });
    test('league_approved → /league/detail/{id}', () {
      expect(routeFromNotification('league_approved', uuid),
          '/league/detail/$uuid');
    });
    // 블라인드 리그 결과 공개 — 눌러서 바로 공개된 순위를 본다.
    test('league_result → /league/detail/{id}', () {
      expect(routeFromNotification('league_result', uuid),
          '/league/detail/$uuid');
      expect(routeFromNotification('league_result', null), isNull);
    });

    // target_id 가 없으면 보낼 곳이 없다. 라우팅하지 않는다 (알림함에 남는다).
    test('리그 알림에 target_id 가 없으면 null', () {
      expect(routeFromNotification('league_invite', null), isNull);
      expect(routeFromNotification('league_start', null), isNull);
      expect(routeFromNotification('league_approved', null), isNull);
    });
  });

  /// 문의 알림. 운영자(role=admin)에게만 오고, 탭하면 **문의함**으로 간다.
  ///
  /// 쪽지 목록(`/dm`)으로 보내면 안 된다. 운영자는 그 대화의 참가자가
  /// 아니라서 쪽지 목록에 그 대화가 **없다** — 탭했더니 빈 목록이 나오는
  /// 길이다. 실제로 'inquiry' 타입을 만든 날 앱이 이 타입을 몰라서 알림이
  /// "알림" 으로만 뜨고 탭해도 아무 일이 없었다.
  group('문의 알림', () {
    test('문의함으로 간다', () {
      expect(routeFromNotification('inquiry', 'conv-1'), '/inquiry');
    });

    test('대화 id 가 없어도 문의함으로 간다', () {
      // 목록으로 보내는 라우트라 대화 id 에 기대지 않는다.
      expect(routeFromNotification('inquiry', null), '/inquiry');
    });

    test('쪽지 목록으로 보내지 않는다', () {
      expect(routeFromNotification('inquiry', 'conv-1'), isNot('/dm'));
    });
  });

}