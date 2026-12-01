import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:fishing_competition/features/league/presentation/widgets/league_load_error.dart';

/// 사용자에게 서버 예외 문장을 그대로 보여주지 않는다.
///
/// 지워진 리그를 열면 PostgREST 가 PGRST116 을 던지는데, 화면이 그걸 그대로
/// 띄워 「Cannot coerce the result to a single JSON object」 가 보였다.
void main() {
  group('없는 리그', () {
    test('리포지토리가 던지는 전용 예외', () {
      final t = leagueLoadErrorText(const LeagueNotFoundException('abc'));
      expect(t.title, '삭제된 리그입니다');
      expect(t.hint, contains('지웠거나'));
    });

    test('리포지토리를 안 거치고 올라온 PostgREST 오류도 같은 말로', () {
      final raw = Exception(
          'PostgrestException(message: Cannot coerce the result to a single '
          'JSON object, code: PGRST116, details: The result contains 0 rows)');
      expect(leagueLoadErrorText(raw).title, '삭제된 리그입니다');
    });
  });

  group('그 밖의 실패', () {
    test('네트워크가 끊긴 경우', () {
      expect(leagueLoadErrorText(Exception('SocketException: failed')).title,
          '연결이 끊겼어요');
    });

    test('모르는 오류는 다시 시도하라고만 한다', () {
      final t = leagueLoadErrorText(Exception('무슨 일인지 모르겠는 오류'));
      expect(t.title, '리그를 불러오지 못했어요');  // '리그을' 이 아니다
      expect(t.hint, contains('다시 시도'));
    });

    test('어떤 경우에도 예외 문장을 그대로 내보내지 않는다', () {
      const noisy = 'PostgrestException(message: Cannot coerce...)';
      final t = leagueLoadErrorText(Exception(noisy));
      expect(t.title.contains('Exception'), isFalse);
      expect(t.hint.contains('Exception'), isFalse);
    });
  });
}
