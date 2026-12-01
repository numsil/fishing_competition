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
      expect(
        bannerRouteFor(type: 'dm', currentPath: '/dm', isForeground: true),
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
}
