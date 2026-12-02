import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/features/league/data/league_model.dart';

/// 리그 시각이 9시간 밀려 있던 것을 고정한다.
///
/// 서버는 UTC 로 준다. 화면은 `DateFormat(...).format(league.endTime)` 로
/// 그대로 찍으므로, 모델이 **로컬 시각**을 들고 있어야 한다. UTC DateTime 을
/// 그대로 들고 있으면 DateFormat 이 UTC 벽시계를 찍어, 저장 쪽 실수와
/// 상쇄되며 화면만 맞아 보인다 — 그래서 서버의 자동 종료만 9시간 늦었다.
void main() {
  Map<String, dynamic> row({
    String start = '2026-12-02T06:00:00+00:00',
    String end = '2026-12-02T09:00:00+00:00',
  }) =>
      {
        'id': 'l1',
        'host_id': 'u1',
        'title': '백곡지',
        'location': '백곡지',
        'start_time': start,
        'end_time': end,
        'created_at': '2026-12-01T00:00:00+00:00',
      };

  test('서버의 UTC 시각을 로컬로 들고 있다', () {
    final l = League.fromJson(row());
    expect(l.startTime.isUtc, isFalse);
    expect(l.endTime.isUtc, isFalse);
  });

  test('같은 순간을 가리킨다 — 값을 밀어서는 안 된다', () {
    final l = League.fromJson(row());
    expect(l.startTime.toUtc().hour, 6);
    expect(l.endTime.toUtc().hour, 9);
  });

  test('보낼 때는 Z 가 붙은 UTC 로 나간다', () {
    // 시간대 표시 없이 보내면 timestamptz 컬럼이 UTC 로 오해한다.
    final l = League.fromJson(row());
    final json = l.toJson();
    expect((json['start_time'] as String).endsWith('Z'), isTrue);
    expect((json['end_time'] as String).endsWith('Z'), isTrue);
  });

  test('읽고 다시 보내도 순간이 보존된다', () {
    final l = League.fromJson(row());
    final back = League.fromJson(row(
      start: l.toJson()['start_time'] as String,
      end: l.toJson()['end_time'] as String,
    ));
    expect(back.startTime.isAtSameMomentAs(l.startTime), isTrue);
    expect(back.endTime.isAtSameMomentAs(l.endTime), isTrue);
  });
}
