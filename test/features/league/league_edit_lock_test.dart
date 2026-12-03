import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/features/league/presentation/screens/league_create_screen.dart';

/// 끝난 대회의 설정은 잠근다.
///
/// 규칙·마리수 제한은 읽는 시점에 순위를 만든다. 끝난 대회의 규칙을 바꾸면
/// 이미 확정됐던 최종 순위가 뒤집힌다. 종료든 취소든 끝난 건 같으므로 둘 다
/// 잠근다.
void main() {
  group('leagueEditIsLocked — 수정 잠금', () {
    test('모집중·진행중은 수정할 수 있다', () {
      expect(leagueEditIsLocked('recruiting'), isFalse);
      expect(leagueEditIsLocked('in_progress'), isFalse);
    });

    test('종료된 대회는 잠근다', () {
      expect(leagueEditIsLocked('completed'), isTrue);
    });

    test('취소된 대회도 잠근다', () {
      // 취소된 대회의 규칙을 바꾸면 취소 전에 올린 조과로 매겨지는
      // 순위가 달라진다.
      expect(leagueEditIsLocked('canceled'), isTrue);
    });

    test('새로 만드는 중(상태 없음)은 당연히 안 잠근다', () {
      expect(leagueEditIsLocked(null), isFalse);
    });
  });

  group('leagueEditLockNotice — 잠금 안내 문구', () {
    test('종료는 종료라고 한다', () {
      expect(leagueEditLockNotice('completed'),
          '종료된 리그입니다. 간단소개와 대회소개만 수정할 수 있습니다.');
    });

    test('취소는 취소라고 한다', () {
      expect(leagueEditLockNotice('canceled'),
          '취소된 리그입니다. 간단소개와 대회소개만 수정할 수 있습니다.');
    });
  });
}
