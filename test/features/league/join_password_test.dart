import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:fishing_competition/features/league/presentation/widgets/join_password_dialog.dart';

/// 비공개 리그를 '비번방' 으로 열 수 있게 했다.
///
/// 서버는 결과를 코드로 돌려준다. 그대로 띄우면 사용자가 `not_recruiting`
/// 같은 글자를 읽게 되므로 문장으로 바꿔서 보여 준다.
void main() {
  group('서버 코드 → 사람이 읽을 문장', () {
    test('아는 코드는 저마다 다른 말을 한다', () {
      final msgs = <String, String>{
        for (final c in [
          'wrong', 'full', 'not_recruiting', 'no_password', 'not_found',
          'already', 'joined',
        ])
          c: joinPasswordMessage(c)
      };
      expect(msgs.values.toSet().length, msgs.length,
          reason: '코드마다 다른 문구여야 무엇이 잘못됐는지 안다');
      for (final m in msgs.values) {
        expect(m, isNotEmpty);
        expect(m.contains('_'), isFalse, reason: '코드가 그대로 새어 나왔다: $m');
      }
    });

    test('모르는 코드도 빈 화면 대신 안내를 준다', () {
      expect(joinPasswordMessage('뭔가_새_코드'), isNotEmpty);
    });
  });

  group('비공개 = 비번방', () {
    test('비밀번호 최소 길이는 2자', () {
      expect(kMinJoinPasswordLength, 2);
    });
  });

  group('서버 쪽 약속', () {
    final sql = File(
      'supabase/migrations/20261201040000_league_join_password.sql',
    ).readAsStringSync();

    test('비밀번호는 해시로만 저장한다', () {
      expect(sql.contains('gen_salt'), isTrue);
      expect(sql.contains('crypt('), isTrue);
    });

    test('앱은 해시를 읽지도 쓰지도 못한다', () {
      expect(
        sql.contains(
            'REVOKE SELECT (join_password), INSERT (join_password), UPDATE (join_password)'),
        isTrue,
      );
    });

    test('걸렸는지 여부만 공개한다', () {
      expect(sql.contains('has_join_password'), isTrue);
      expect(sql.contains('GENERATED ALWAYS AS (join_password IS NOT NULL)'),
          isTrue);
    });

    test('비밀번호가 맞으면 승인 대기 없이 바로 들어간다', () {
      expect(sql.contains("VALUES (p_league_id, v_me, 'approved')"), isTrue);
    });

    test('비밀번호 변경은 개설자만', () {
      expect(sql.contains('v_host <> auth.uid()'), isTrue);
    });

    test('RPC 는 로그인 사용자에게만 열려 있다', () {
      expect(sql.contains('TO authenticated'), isTrue);
      expect(sql.contains('FROM PUBLIC, anon'), isTrue);
    });
  });
}
