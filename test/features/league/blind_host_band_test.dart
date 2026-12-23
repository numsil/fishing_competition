import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_detail_screen.dart';

/// 블라인드 리그 화면 위쪽, 개설자에게만 보이는 띠.
///
/// 리그 화면에서는 개설자도 순위를 못 본다(12/22 결정). 순위는 '대회 관리' 에
/// 있으니 띠가 그리로 가는 길이 된다.
void main() {
  testWidgets('대회 관리에서 볼 수 있다고 알려 주고, 누르면 그리로 간다',
      (tester) async {
    var tapped = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(body: blindHostBand(onTap: () => tapped++)),
    ));

    expect(find.text('블라인드 리그 · 순위는 대회 관리에서 볼 수 있어요'),
        findsOneWidget);
    await tester.tap(find.text('블라인드 리그 · 순위는 대회 관리에서 볼 수 있어요'));
    await tester.pumpAndSettle();
    expect(tapped, 1);
  });
}
