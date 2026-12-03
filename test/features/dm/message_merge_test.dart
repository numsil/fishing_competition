import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/features/dm/data/dm_repository.dart';

/// 쪽지 목록을 합치는 규칙.
///
/// 전에는 받은 순서대로 뒤에 붙이기만 했다. 구독과 조회가 동시에 돌기
/// 때문에 **realtime 으로 온 새 메시지가 조회 결과보다 먼저 도착할 수
/// 있고**, 그러면 새 메시지가 옛 메시지보다 위에 박힌다.
///
/// 재접속할 때마다 다시 읽어오는 것도 필요하다 (백그라운드에 있던 동안
/// 온 메시지는 realtime 으로 못 받는다). 그러면 같은 메시지를 두 번
/// 받게 되므로 중복을 지워야 한다.
void main() {
  DmMessage msg(String id, String time) => DmMessage(
        id: id,
        conversationId: 'c1',
        senderId: 's1',
        content: id,
        isRead: false,
        createdAt: DateTime.parse(time),
      );

  test('시간순으로 정렬한다 — 새 메시지가 먼저 도착해도', () {
    // realtime 이 t3 을 먼저 주고, 그 뒤에 조회가 t1·t2 를 준 상황.
    final merged = mergedByTime(
      [msg('c', '2026-12-04T10:03:00Z')],
      [msg('a', '2026-12-04T10:01:00Z'), msg('b', '2026-12-04T10:02:00Z')],
    );
    expect(merged.map((m) => m.id), ['a', 'b', 'c']);
  });

  test('같은 메시지를 두 번 받으면 하나만 남는다', () {
    final merged = mergedByTime(
      [msg('a', '2026-12-04T10:01:00Z')],
      [msg('a', '2026-12-04T10:01:00Z'), msg('b', '2026-12-04T10:02:00Z')],
    );
    expect(merged.map((m) => m.id), ['a', 'b']);
  });

  test('시각이 같으면 id 로 순서를 고정한다 — 다시 읽을 때마다 뒤바뀌면 안 된다', () {
    final merged = mergedByTime(
      [msg('b', '2026-12-04T10:00:00Z')],
      [msg('a', '2026-12-04T10:00:00Z')],
    );
    expect(merged.map((m) => m.id), ['a', 'b']);
  });

  test('빈 목록도 다룬다', () {
    expect(mergedByTime([], []), isEmpty);
    expect(mergedByTime([], [msg('a', '2026-12-04T10:00:00Z')]).length, 1);
  });

  group('다시 읽어올 기준 시각', () {
    test('가진 것이 없으면 null — 전체를 읽어야 한다', () {
      expect(newestCreatedAt([]), isNull);
    });

    test('가장 최근 메시지의 시각 — 그 뒤만 읽으면 된다', () {
      // 대화 전체를 매번 다시 내려받으면 egress 가 낭비된다.
      expect(
        newestCreatedAt([
          msg('a', '2026-12-04T10:01:00Z'),
          msg('b', '2026-12-04T10:05:00Z'),
          msg('c', '2026-12-04T10:03:00Z'),
        ]),
        DateTime.parse('2026-12-04T10:05:00Z'),
      );
    });
  });
}
