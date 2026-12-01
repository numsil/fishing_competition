import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/utils/load_error_text.dart';

void main() {
  group('actionErrorText', () {
    test('서버가 한국어로 보낸 설명이 있으면 그대로 쓴다', () {
      // 트리거가 사람에게 할 말을 이미 써 보낸 경우. 우리가 '잠시 뒤 다시'
      // 로 덮으면 거짓말이 된다 — 다시 해도 똑같이 막힌다.
      const err =
          'PostgrestException(message: 참가자가 2명 이상이어야 대회를 시작할 수 있습니다. (현재 1명), '
          'code: 23514, details: null, hint: null)';
      expect(
        actionErrorText(err, failed: '시작하지 못했어요.'),
        '참가자가 2명 이상이어야 대회를 시작할 수 있습니다. (현재 1명)',
      );
    });

    test('서버의 영문 메시지는 사용자에게 보여주지 않는다', () {
      const err =
          'PostgrestException(message: Cannot coerce the result to a single '
          'JSON object, code: PGRST116, details: The result contains 0 rows, '
          'hint: null)';
      final text = actionErrorText(err, failed: '삭제하지 못했어요.');
      expect(text, '삭제하지 못했어요. 이미 지워졌을 수 있어요.');
      expect(text.contains('PGRST'), isFalse);
      expect(text.contains('coerce'), isFalse);
    });

    test('네트워크가 끊긴 경우', () {
      expect(
        actionErrorText(
            'ClientException with SocketException: Failed host lookup',
            failed: '저장하지 못했어요.'),
        '저장하지 못했어요. 연결을 확인하고 다시 시도해주세요.',
      );
    });

    test('권한 문제', () {
      expect(
        actionErrorText('permission denied for function foo',
            failed: '개설하지 못했어요.'),
        '개설하지 못했어요. 권한이 없어요. 로그아웃 후 다시 로그인해보세요.',
      );
    });

    test('같은 것을 두 번 보낸 경우', () {
      expect(
        actionErrorText('duplicate key value violates unique constraint',
            failed: '등록하지 못했어요.'),
        '등록하지 못했어요. 이미 처리된 것 같아요.',
      );
    });

    test('알 수 없는 예외는 뭉뚱그리되 원문은 숨긴다', () {
      final text = actionErrorText(
          Exception('RangeError (index): Invalid value: Not in range'),
          failed: '처리하지 못했어요.');
      expect(text, '처리하지 못했어요. 잠시 뒤 다시 시도해주세요.');
      expect(text.contains('RangeError'), isFalse);
    });

    test('덤프처럼 긴 한국어는 설명으로 보지 않는다', () {
      final long = '가' * 200;
      expect(
        actionErrorText(Exception(long), failed: '저장하지 못했어요.'),
        '저장하지 못했어요. 잠시 뒤 다시 시도해주세요.',
      );
    });
  });

  group('serverMessage', () {
    test('한글이 없으면 null', () {
      expect(serverMessage('PostgrestException(message: boom, code: 42501)'),
          isNull);
    });

    test('마침표가 없으면 붙여 준다', () {
      expect(serverMessage(Exception('이미 참가 중이에요')), '이미 참가 중이에요.');
    });
  });

  group('화면에 예외 원문이 남아 있지 않다', () {
    test("lib 안에 '실패: \$e' 가 하나도 없다", () {
      // 이 테스트가 깨지면 누군가 예외를 사용자에게 그대로 띄우는 코드를
      // 다시 넣은 것이다. actionErrorText 를 쓰면 된다.
      final found = <String>[];
      for (final f in Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) =>
              f.path.endsWith('.dart') &&
              !f.path.endsWith('.g.dart') &&
              !f.path.endsWith('.freezed.dart'))) {
        // debugPrint 는 콘솔 로그다 — 사용자에게 보이지 않으므로 둔다.
        final bad = f
            .readAsStringSync()
            .split('\n')
            .where((l) => l.contains(r'실패: $e') || l.contains(r'실패: $error'))
            .where((l) => !l.contains('debugPrint'));
        if (bad.isNotEmpty) found.add(f.path);
      }
      expect(found, isEmpty,
          reason: '예외 원문이 사용자에게 보인다:\n${found.join('\n')}');
    });
  });
}
