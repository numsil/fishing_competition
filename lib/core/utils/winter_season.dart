import 'package:flutter/foundation.dart';

/// 겨울 장식(가운데 버튼 그림, 피드 맨 위 눈)을 켤 때인지 알려 준다.
///
/// 12·1·2월에만 켜진다. 폰의 시계(지역 시간)를 본다 — 한국 사용자는 한국
/// 시간 12월 1일 0시에 켜지고 3월 1일 0시에 꺼진다. 앱을 켜 둔 채 날이
/// 바뀌면 화면을 다시 그릴 때 바뀐다.
///
/// 앱 아이콘은 이 값과 상관없다 — 아이콘은 앱을 만들 때 정해지므로
/// 다음 업데이트 때 원래 그림으로 되돌린다.
class WinterSeason {
  WinterSeason._();

  /// 시험에서 날짜를 바꿔 보려고 둔다. 앱에서는 건드리지 않는다.
  @visibleForTesting
  static DateTime Function() debugNow = DateTime.now;

  static bool isOn([DateTime? now]) {
    final month = (now ?? debugNow()).month;
    return month == DateTime.december ||
        month == DateTime.january ||
        month == DateTime.february;
  }
}
