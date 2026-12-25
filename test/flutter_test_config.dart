import 'dart:async';

import 'package:fishing_competition/core/utils/winter_season.dart';

/// 모든 시험 파일 앞에서 한 번 돈다.
///
/// 겨울 장식(12~2월)은 날짜로 켜지고, 켜지면 가운데 버튼과 피드 맨 위에서
/// 눈이 계속 내린다. 그러면 '움직임이 멈출 때까지 기다리는' 시험이 겨울에만
/// 끝나지 않는다. 시험 결과가 계절 따라 달라지지 않게 평소 날짜(2026-06-15)로
/// 고정한다. 겨울을 보는 시험은 그 안에서 날짜를 바꾸고 끝나면 되돌린다.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  WinterSeason.debugNow = () => DateTime(2026, 6, 15);
  await testMain();
}
