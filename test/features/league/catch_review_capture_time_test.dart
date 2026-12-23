import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/feed/data/post_model.dart';
import 'package:fishing_competition/features/league/presentation/widgets/catch_review_item.dart';

/// 오프라인에서 몇 시간 전에 찍은 사진이 한꺼번에 올라와도, 호스트가 심사
/// 탭에서 언제 찍은 조과인지, 서버가 촬영 시각을 확인했는지 바로 본다.
Future<void> _pump(WidgetTester tester, Post post) {
  return tester.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    home: Scaffold(
      body: CatchReviewItem(
        post: post,
        isDark: true,
        onTap: () {},
        onHold: () {},
        onUnhold: () {},
      ),
    ),
  ));
}

Post _post({DateTime? capturedAt, bool? captureVerified}) => Post(
      id: 'p1',
      userId: 'u1',
      leagueId: 'l1',
      imageUrl: '',
      length: 45,
      reviewStatus: captureVerified == false ? 'held' : 'approved',
      createdAt: DateTime.utc(2026, 12, 13, 23, 0),
      capturedAt: capturedAt,
      captureVerified: captureVerified,
    );

void main() {
  final t = DateTime.utc(2026, 12, 13, 21, 32);
  String line(DateTime t) => '촬영 ${DateFormat('MM.dd HH:mm').format(t.toLocal())}';

  testWidgets('확인 안 된 촬영은 촬영 시각과 "확인 안 됨"을 보여 준다', (tester) async {
    await _pump(tester, _post(capturedAt: t, captureVerified: false));
    expect(find.textContaining(line(t)), findsOneWidget);
    expect(find.textContaining('확인 안 됨'), findsOneWidget);
  });

  testWidgets('확인된 촬영은 "확인 안 됨"이 없다', (tester) async {
    await _pump(tester, _post(capturedAt: t, captureVerified: true));
    expect(find.textContaining(line(t)), findsOneWidget);
    expect(find.textContaining('확인 안 됨'), findsNothing);
  });

  testWidgets('예전 글(촬영 시각 없음)은 촬영 줄이 없다', (tester) async {
    await _pump(tester, _post());
    expect(find.textContaining('촬영 '), findsNothing);
  });
}
