import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/features/notifications/presentation/screens/notification_screen.dart';

/// 알림함 한 줄의 굵은 글. 종류마다 한 문장이다.
void main() {
  test('블라인드 리그 결과 공개는 보낸 사람 대신 일어난 일을 말한다', () {
    // 보낸 사람은 개설자지만 개설자가 무엇을 한 게 아니다 — 대회가 끝나
    // 가려 둔 순위가 열린 것이다.
    expect(notificationLabel('league_result', '홍길동'), '리그 결과가 공개됐어요');
  });

  test('있던 알림 문장은 그대로다', () {
    expect(notificationLabel('league_start', '홍길동'), '홍길동님이 리그를 시작했습니다');
    expect(notificationLabel('dm', '홍길동'), '홍길동님의 메시지');
    expect(notificationLabel('inquiry', '홍길동'), '홍길동님의 문의');
    expect(notificationLabel('league_approved', '홍길동'), '홍길동님이 참가를 승인했습니다');
  });

  test('모르는 종류는 알림', () {
    expect(notificationLabel('bogus', '홍길동'), '알림');
  });
}
