import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/notifications/notification_banner_rules.dart';

void main() {
  group('bannerRouteFor', () {
    test('포그라운드가 아니면 안 띄운다', () {
      // 백그라운드에서 받은 것이 복귀 순간 우르르 뜨면 안 된다.
      expect(
        bannerRouteFor(type: 'dm', currentPath: '/feed', isForeground: false),
        isNull,
      );
    });

    test('라우트로 바꿀 수 없는 종류는 안 띄운다', () {
      expect(
        bannerRouteFor(
            type: 'unknown_type', currentPath: '/feed', isForeground: true),
        isNull,
      );
      // follow 는 actorId 가 없으면 갈 곳이 없다.
      expect(
        bannerRouteFor(type: 'follow', currentPath: '/feed', isForeground: true),
        isNull,
      );
    });

    test('이미 그 화면을 보고 있으면 안 띄운다', () {
      // 쪽지로 쓰면 안 된다 — 모든 쪽지가 `/dm` 한 라우트라 '목록에 있음'
      // 과 '그 대화를 읽는 중' 이 구별되지 않는다. 쪽지 규칙은 아래
      // '쪽지 — 목록에 있는 것과 대화를 읽는 것은 다르다' 에 있다.
      expect(
        bannerRouteFor(
          type: 'league_start',
          targetId: 'l1',
          currentPath: '/league/detail/l1',
          isForeground: true,
        ),
        isNull,
      );
    });

    test('보고 있는 글의 댓글 알림은 안 띄운다 — 하위 경로·쿼리가 붙어도', () {
      expect(
        bannerRouteFor(
          type: 'comment',
          targetId: 'p1',
          currentPath: '/post/p1',
          isForeground: true,
        ),
        isNull,
      );
      expect(
        bannerRouteFor(
          type: 'comment',
          targetId: 'p1',
          currentPath: '/post/p1/comments',
          isForeground: true,
        ),
        isNull,
      );
    });

    test('다른 화면이면 갈 라우트를 돌려준다', () {
      expect(
        bannerRouteFor(type: 'dm', currentPath: '/feed', isForeground: true),
        '/dm',
      );
      expect(
        bannerRouteFor(
          type: 'league_start',
          targetId: 'L1',
          currentPath: '/feed',
          isForeground: true,
        ),
        '/league/detail/L1',
      );
      expect(
        bannerRouteFor(
          type: 'follow',
          actorId: 'u9',
          currentPath: '/feed',
          isForeground: true,
        ),
        '/user/u9',
      );
    });

    test('대화방에 있어도 다른 사람의 쪽지는 띄운다', () {
      // /dm 은 **목록** 라우트다. 접두사만 보고 /dm/chat 까지 '같은 화면'
      // 으로 묶으면, A 와 대화하는 동안 B 가 보낸 쪽지를 통째로 삼킨다.
      expect(
        bannerRouteFor(type: 'dm', currentPath: '/dm/chat', isForeground: true),
        '/dm',
      );
    });

    test('다른 글을 보는 중이면 댓글 알림을 띄운다', () {
      // 앞 글자가 겹치는 id 가 같은 화면으로 오인되면 안 된다.
      expect(
        bannerRouteFor(
          type: 'comment',
          targetId: 'p1',
          currentPath: '/post/p12',
          isForeground: true,
        ),
        '/post/p1',
      );
    });
  });

  group('쪽지 — 목록에 있는 것과 대화를 읽는 것은 다르다', () {
    // 실기기에서 드러난 것: 배너를 탭하면 /dm 으로 가고, 그 뒤로는 "보고
    // 있는 화면" 이라 **이후 쪽지 배너가 전부 삼켜졌다**. 사용자에게는
    // "한 번만 오고 안 온다" 로 보인다. 목록에 있는 건 그 대화를 읽는 게
    // 아니다.
    test('쪽지함 목록에 있어도 새 쪽지는 띄운다', () {
      expect(
        bannerRouteFor(
          type: 'dm',
          targetId: 'conv1',
          currentPath: '/dm',
          isForeground: true,
        ),
        '/dm',
      );
    });

    test('읽고 있는 그 대화의 쪽지만 삼킨다', () {
      expect(
        bannerRouteFor(
          type: 'dm',
          targetId: 'conv1',
          currentPath: '/dm/chat',
          openConversationId: 'conv1',
          isForeground: true,
        ),
        isNull,
      );
    });

    test('다른 대화를 읽는 중이면 띄운다', () {
      expect(
        bannerRouteFor(
          type: 'dm',
          targetId: 'conv2',
          currentPath: '/dm/chat',
          openConversationId: 'conv1',
          isForeground: true,
        ),
        '/dm',
      );
    });
  });
}
