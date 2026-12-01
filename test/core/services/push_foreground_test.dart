import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 앱이 켜져 있을 때는 OS 알림 대신 앱 안 배너가 뜬다.
void main() {
  final src = File('lib/core/services/push_service.dart').readAsStringSync();

  test('앱이 켜져 있을 때 OS 알림을 띄우지 않는다', () {
    // 두면 안드로이드에서 OS 알림과 앱 배너가 둘 다 뜬다. 아이폰은 이
    // 경로가 Platform.isAndroid 로 막혀 아무것도 안 떴다 — 배너가 두
    // 플랫폼을 모두 덮으므로 이 경로 자체가 필요 없다.
    expect(src.contains('_showForeground'), isFalse);
    expect(src.contains('FirebaseMessaging.onMessage.listen'), isFalse);
    expect(src.contains('Platform.isAndroid'), isFalse);
  });

  test('iOS 포그라운드에서 시스템 배너를 띄우지 않는다', () {
    // setForegroundNotificationPresentationOptions(alert: true) 가 바로
    // 그 배너를 그리게 하는 옵션이다. 앱 안 배너와 겹쳐 같은 알림이 두 번
    // 뜬다 — 설계서의 '아이폰은 아무것도 안 뜬다' 는 전제가 틀렸다.
    expect(src, contains('alert: false'));
    expect(src.contains('alert: true'), isFalse);
  });

  test('백그라운드 알림의 탭 라우팅은 그대로 둔다', () {
    expect(src, contains('onMessageOpenedApp'));
    expect(src, contains('getInitialMessage'));
  });
}
