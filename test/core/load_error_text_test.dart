import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/utils/load_error_text.dart';

/// 서버 예외 문장을 사용자에게 그대로 보여 주지 않는다.
///
/// 「PostgrestException(message: Cannot coerce the result to a single JSON
/// object, code: PGRST116 …)」 를 읽고 무엇을 해야 할지 아는 사람은 없다.
void main() {
  final gone = Exception(
      'PostgrestException(message: Cannot coerce the result to a single '
      'JSON object, code: PGRST116, details: The result contains 0 rows)');

  group('사라진 것', () {
    test('못 불러왔다가 아니라 없다고 말한다', () {
      expect(loadErrorText(gone, subject: '리그').title, '삭제된 리그입니다');
      expect(loadErrorText(gone, subject: '상품').title, '삭제된 상품입니다');
    });

    test('왜 그런지도 한 줄 덧붙인다', () {
      expect(loadErrorText(gone).hint, isNotEmpty);
    });
  });

  group('계정 정보가 없는 것', () {
    // `get_user_profile_summary` 는 users 행이 없으면 **HTTP 200 에 본문
    // null** 을 준다. 저장소는 그것을 `Exception('User not found')` 로
    // 바꾸고, 그 예외가 분류되지 않아 "프로필을 불러오지 못했어요" 로
    // 뭉개졌다. 서버 로그는 200 이라 정상처럼 보이고 화면은 이유를 안
    // 말하니, 2026-12-03 원인을 찾는 데 한참이 걸렸다.
    final noAccount = Exception('User not found');

    test('다시 시도하라고 하지 않는다 — 시도해도 똑같다', () {
      expect(loadErrorText(noAccount, subject: '프로필').hint,
          isNot(contains('다시 시도')));
    });

    test('계정 정보가 없다고 말한다', () {
      expect(loadErrorText(noAccount, subject: '프로필').title,
          contains('계정 정보'));
    });
  });

  group('그 밖의 실패', () {
    test('네트워크', () {
      expect(loadErrorText(Exception('SocketException: failed')).title,
          '연결이 끊겼어요');
    });

    test('권한', () {
      expect(loadErrorText(Exception('JWT expired')).title, '권한이 없어요');
    });

    test('모르는 오류는 다시 시도하라고만', () {
      final t = loadErrorText(Exception('???'), subject: '리그');
      expect(t.title, '리그를 불러오지 못했어요');
      expect(t.hint, contains('다시 시도'));
    });
  });

  group('조사', () {
    test('받침이 없으면 를', () {
      expect(objectParticle('리그'), '를');
      expect(objectParticle('조과'), '를');
    });

    test('받침이 있으면 을', () {
      expect(objectParticle('프로필'), '을');
      expect(objectParticle('상품'), '을');
      expect(objectParticle('기록'), '을');
    });

    test('한글이 아니면 를', () {
      expect(objectParticle('DM'), '를');
      expect(objectParticle(''), '를');
    });
  });

  group('어떤 경우에도', () {
    test('예외 문장이 새어 나가지 않는다', () {
      for (final e in [gone, Exception('SocketException'), Exception('???')]) {
        final t = loadErrorText(e, subject: '리그');
        expect(t.title.contains('Exception'), isFalse);
        expect(t.title.contains('PGRST'), isFalse);
        expect(t.hint.contains('Exception'), isFalse);
      }
    });
  });
}
