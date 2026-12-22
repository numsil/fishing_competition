import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// 블라인드 리그와 자동 종료 시각을 모델 한 곳에서만 판단한다.
///
/// 가려짐 = 블라인드 + 진행중. 모집중에는 참가자 명단을 순위 함수로 그려서
/// 가리면 명단이 빈다. 끝나거나(=결과 공개) 취소되면 가림을 푼다.
Map<String, dynamic> _json({Object? isBlind, Object? autoEndAt}) => {
      'id': 'L1',
      'host_id': 'h',
      'title': '테스트',
      'location': '백곡지',
      'start_time': '2026-12-22T01:00:00Z',
      'end_time': '2026-12-22T05:00:00Z',
      'status': 'in_progress',
      'created_at': '2026-12-01T00:00:00Z',
      if (isBlind != null) 'is_blind': isBlind,
      if (autoEndAt != null) 'auto_end_at': autoEndAt,
    };

League _l({bool isBlind = false, String status = 'in_progress', DateTime? end}) =>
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
  group('서버 값 읽기', () {
    test('is_blind·auto_end_at 을 읽는다 — 시각은 화면 시간대로', () {
      final l = League.fromJson(
          _json(isBlind: true, autoEndAt: '2026-12-22T14:59:00Z'));
      expect(l.isBlind, isTrue);
      expect(l.autoEndAt, DateTime.parse('2026-12-22T14:59:00Z').toLocal());
    });

    test('두 칸이 없으면(옛 캐시·목록 읽기) 블라인드 아님, 시각 없음', () {
      final l = League.fromJson(_json());
      expect(l.isBlind, isFalse);
      expect(l.autoEndAt, isNull);
    });
  });

  group('가려짐(resultsHidden)', () {
    test('블라인드 + 진행중만 가려진다', () {
      expect(_l(isBlind: true).resultsHidden, isTrue);
    });

    test('블라인드여도 모집중·끝남·취소는 안 가려진다', () {
      for (final s in ['recruiting', 'completed', 'canceled']) {
        expect(_l(isBlind: true, status: s).resultsHidden, isFalse, reason: s);
      }
    });

    test('블라인드가 아니면 진행중이어도 안 가려진다', () {
      expect(_l().resultsHidden, isFalse);
    });
  });

  group('끝나는 시각', () {
    final end = DateTime(2026, 12, 22, 14);

    test('끝나는 그 순간부터 지난 것으로 본다', () {
      expect(_l(end: end).isPastEndTime(end), isTrue);
      expect(
          _l(end: end).isPastEndTime(end.subtract(const Duration(seconds: 1))),
          isFalse);
    });

    test('팀 잠금: 끝남·취소이거나 끝나는 시각이 지났으면 잠긴다', () {
      final before = end.subtract(const Duration(minutes: 1));
      expect(_l(status: 'completed', end: end).teamLocked(before), isTrue);
      expect(_l(status: 'canceled', end: end).teamLocked(before), isTrue);
      expect(_l(end: end).teamLocked(end), isTrue);
      expect(_l(end: end).teamLocked(before), isFalse);
    });
  });
}
