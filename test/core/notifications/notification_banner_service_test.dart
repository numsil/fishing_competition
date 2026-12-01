import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/notifications/notification_banner_service.dart';

void main() {
  group('payloadFromRow', () {
    test('행을 payload 로 옮긴다', () {
      final p = payloadFromRow({
        'id': 'n1',
        'type': 'dm',
        'body': '안녕',
        'actor_id': 'u1',
        'target_id': 'c9',
      });
      expect(p!.id, 'n1');
      expect(p.type, 'dm');
      expect(p.body, '안녕');
      expect(p.actorId, 'u1');
      expect(p.targetId, 'c9');
    });

    test('필수 필드가 없으면 null', () {
      expect(payloadFromRow({'body': '안녕'}), isNull);
      expect(payloadFromRow({'id': 'n1'}), isNull);
      expect(payloadFromRow(const {}), isNull);
    });

    test('actor 이름이 없어도 payload 를 만든다 — 실시간은 조인을 주지 않는다', () {
      final p = payloadFromRow({'id': 'n1', 'type': 'dm', 'body': '안녕'});
      expect(p!.actorName, '');
      expect(p.actorAvatarUrl, isNull);
    });

    test('본문이 없으면 빈 문자열', () {
      final p = payloadFromRow({'id': 'n1', 'type': 'follow'});
      expect(p!.body, '');
    });
  });

  group('보낸 사람을 채운다', () {
    final src = File('lib/core/notifications/notification_banner_service.dart')
        .readAsStringSync();

    test('배너를 띄운 뒤 보낸 사람 이름·사진을 채운다', () {
      // 실시간 payload 에는 조인이 없다. 그대로 두면 **모든 배너**에 보낸
      // 사람이 안 나오고, 팔로우 알림은 '회원님을 팔로우하기 시작했습니다'
      // 만 떠서 누군지 알 수 없다.
      expect(src, contains('fetchActor'));
      expect(src, contains('copyWithActor'));
    });

    test('먼저 띄우고 나중에 채운다 — 이름 때문에 배너가 늦지 않게', () {
      // 조회를 기다렸다 띄우면 네트워크가 느릴 때 알림이 늦는다.
      final show = src.indexOf('state = p');
      final fetch = src.indexOf('fetchActor');
      expect(show, greaterThan(-1));
      expect(fetch, greaterThan(show));
    });
  });

  group('구독이 지켜야 하는 것', () {
    final src = File('lib/core/notifications/notification_banner_service.dart')
        .readAsStringSync();

    test('같은 알림 id 가 연달아 오면 한 번만 띄운다', () {
      // 실시간이 끊겼다 붙으면 같은 행이 다시 올 수 있다.
      expect(src, contains('lastShownId'));
    });

    test('계정이 바뀌면 채널을 다시 만든다', () {
      // 로그아웃 후 다른 계정으로 들어갔는데 이전 사용자 필터의 채널이
      // 남아 있으면 남의 알림을 받는다.
      // 세션의 user id 를 watch 하므로 계정이 바뀌면 provider 가 다시
      // 만들어지고, onDispose 가 옛 채널을 뗀다. authStateProvider 를
      // 통째로 watch 하지 않는 것은 egress 규칙(CLAUDE.md)이다.
      expect(src, contains('authStateProvider.select'));
      expect(src, contains('ref.onDispose'));
    });

    test('내 앞으로 온 행만 받는다', () {
      expect(src, contains("column: 'user_id'"));
      expect(src, contains('PostgresChangeEvent.insert'));
    });
  });
}
