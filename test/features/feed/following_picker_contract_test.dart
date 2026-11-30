import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// 검색 패널에서 고른 사람은 **유저 id** 로 넘겨야 한다.
///
/// 고유 이름을 넘겼더니 프로필 화면이 그 글자를 uuid 로 읽다가
/// `invalid input syntax for type uuid: "괴쩌"` (22P02) 로 떨어졌다.
/// 화면 테스트로는 Supabase 가 필요해 잡기 어려워, 호출부를 직접 본다.
void main() {
  final src =
      File('lib/features/feed/presentation/screens/feed_screen.dart')
          .readAsStringSync();

  test('팔로잉 목록은 userId 를 넘긴다', () {
    expect(src.contains('widget.onPick(u.userId)'), isTrue);
    expect(src.contains('onPick(u.userKey'), isFalse,
        reason: '고유 이름을 넘기면 프로필 조회가 uuid 오류로 떨어진다');
    expect(src.contains('onPick(u.username'), isFalse);
  });

  test('가입자 검색 결과도 id 를 넘긴다', () {
    expect(src.contains('onPick(u.id)'), isTrue);
  });

  test('패널 스크롤이 피드까지 올라가지 않게 막혀 있다', () {
    // 막지 않으면 피드의 keyboardDismissBehavior.onDrag 가 키보드를 닫고,
    // 포커스가 풀리며 패널이 사라진다. 재현은 overlay_hit_area_test 에 있다.
    expect(src.contains('onNotification: (_) => true'), isTrue);
  });

  test('패널 바깥 배리어는 불투명하다', () {
    // translucent 면 바깥을 끄는 손짓이 뒤 피드로 새고, 그 스크롤이
    // 키보드를 닫아 패널까지 사라진다.
    expect(src.contains('behavior: HitTestBehavior.opaque'), isTrue);
    expect(
      RegExp(r'behavior: HitTestBehavior\.translucent').hasMatch(src),
      isFalse,
    );
  });
}
