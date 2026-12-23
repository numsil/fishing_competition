import 'package:fishing_competition/features/league/data/league_end_time.dart';
import 'package:flutter_test/flutter_test.dart';

/// 자동 종료 시각 문구. 시각은 서버가 계산해 준 값(autoEndAt)을 그대로 쓰고,
/// 앱은 '오늘/내일/날짜'로 짧게 적기만 한다. 값이 없으면(옛 캐시) 시각을 뺀다.
void main() {
  group('formatAutoEnd', () {
    test('같은 날이면 오늘', () {
      expect(formatAutoEnd(DateTime(2026, 12, 22, 23, 59), DateTime(2026, 12, 22, 15)),
          '오늘 23:59');
    });

    test('다음 날이면 내일 — 밤 11시 넘어 끝나는 리그', () {
      expect(
          formatAutoEnd(DateTime(2026, 12, 23, 0, 30), DateTime(2026, 12, 22, 23, 40)),
          '내일 00:30');
    });

    test('그 밖에는 월/일', () {
      expect(formatAutoEnd(DateTime(2026, 12, 25, 23, 59), DateTime(2026, 12, 22, 10)),
          '12/25 23:59');
    });

    test('자정 넘어 끝난 리그(새벽 1시 끝)를 새벽 2시에 보면 오늘 23:59', () {
      expect(formatAutoEnd(DateTime(2026, 12, 22, 23, 59), DateTime(2026, 12, 22, 2)),
          '오늘 23:59');
    });

    test('연말: 12/31 밤에 본 1/1 00:30 은 내일', () {
      expect(formatAutoEnd(DateTime(2027, 1, 1, 0, 30), DateTime(2026, 12, 31, 23, 40)),
          '내일 00:30');
    });
  });

  group('pastEndNotice — 끝나는 시각이 지난 진행중 리그의 한 줄', () {
    final now = DateTime(2026, 12, 22, 15);

    test('자동 종료 전이면 그 시각까지 보관함에서 올릴 수 있다고 알린다', () {
      expect(pastEndNotice(DateTime(2026, 12, 22, 23, 59), now),
          '대회 시간이 끝났어요 · 찍어 둔 사진은 오늘 23:59까지 보관함에서 올릴 수 있어요');
    });

    test('자동 종료 시각이 지났으면 곧 마감', () {
      expect(pastEndNotice(DateTime(2026, 12, 22, 14, 59), now),
          '대회 시간이 끝났어요 · 곧 마감돼요');
    });

    test('시각을 모르면 시각을 뺀 문장', () {
      expect(pastEndNotice(null, now),
          '대회 시간이 끝났어요 · 찍어 둔 사진은 대회가 마감되기 전에 보관함에서 올려 주세요');
    });
  });

  group('blindNoticeBody — 블라인드 안내 카드 본문', () {
    final now = DateTime(2026, 12, 22, 15);

    test('시각이 있으면 늦어도 그 시각', () {
      expect(blindNoticeBody(DateTime(2026, 12, 22, 23, 59), now),
          '순위와 조과는 대회가 끝나면 공개돼요 · 늦어도 오늘 23:59');
    });

    test('시각을 모르면 앞 문장만', () {
      expect(blindNoticeBody(null, now), '순위와 조과는 대회가 끝나면 공개돼요');
    });

    test('자동 종료 시각이 지났으면(예약 작업이 돌기 전 몇 분) 곧 공개', () {
      expect(blindNoticeBody(DateTime(2026, 12, 22, 14, 59), now),
          '순위와 조과는 대회가 끝나면 공개돼요 · 곧 공개돼요');
    });
  });
}
