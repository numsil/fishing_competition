import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/utils/local_date_time.dart';

/// 서버 시각을 다루는 규칙 하나: **DB 는 UTC, 화면은 로컬.**
///
/// 이 규칙이 없어서 리그 시각이 9시간 밀려 있었다. 저장할 때 `.toUtc()` 를
/// 빼먹어 "15:00" 을 시간대 표시 없이 보냈고, timestamptz 컬럼은 그것을
/// UTC 로 해석해 한국시간 익일 00:00 으로 저장했다. 읽을 때도 `.toLocal()`
/// 이 없어 UTC DateTime 을 그대로 찍는 바람에 **화면만 우연히 맞아 보였고**,
/// 서버의 `end_time < NOW()` 비교만 9시간 늦게 성립했다. 그래서 대회가
/// 끝난 뒤로도 9시간 동안 조과 등록 버튼이 살아 있었다.
void main() {
  const c = LocalDateTimeConverter();

  test('서버가 준 UTC 문자열을 로컬 시각으로 읽는다', () {
    final d = c.fromJson('2026-12-02T06:00:00.000Z');
    expect(d.isUtc, isFalse, reason: '화면이 DateFormat 으로 그대로 찍는다');
    expect(d.toUtc().hour, 6);
  });

  test('오프셋이 붙어 와도 로컬로 읽는다', () {
    // PostgREST 는 `+00:00` 형태로 준다.
    final d = c.fromJson('2026-12-02T06:00:00+00:00');
    expect(d.isUtc, isFalse);
    expect(d.toUtc().hour, 6);
  });

  test('저장할 때는 UTC 로 보낸다', () {
    // 로컬 시각을 그대로 보내면 DB 가 UTC 로 오해한다. 반드시 Z 가 붙어야.
    final local = DateTime(2026, 12, 2, 15);
    final s = c.toJson(local);
    expect(s.endsWith('Z'), isTrue, reason: '시간대 표시 없이 보내면 UTC 로 오해받는다');
    expect(DateTime.parse(s).isAtSameMomentAs(local), isTrue);
  });

  test('로컬 → 저장 → 다시 읽기가 같은 순간이다', () {
    final local = DateTime(2026, 12, 2, 15);
    final back = c.fromJson(c.toJson(local));
    expect(back.isAtSameMomentAs(local), isTrue);
    // 같은 벽시계 시각으로도 보여야 한다 (KST 기기에서 15시는 15시).
    expect(back.hour, local.hour);
  });
}
