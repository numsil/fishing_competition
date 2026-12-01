import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/league/presentation/widgets/league_mode_badge.dart';

/// 목록만 보고 팀전인지 알 수 있어야 한다.
///
/// 개인전에는 일부러 아무것도 붙이지 않는다 — 리그 대부분이 개인전이라
/// 양쪽에 배지를 달면 모든 줄이 배지로 뒤덮인다.
Future<void> _pump(WidgetTester tester, {required bool team}) {
  return tester.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    home: Scaffold(body: Center(child: LeagueModeBadge(isTeamMode: team))),
  ));
}

void main() {
  testWidgets('팀전이면 배지가 보인다', (tester) async {
    await _pump(tester, team: true);
    expect(find.text('팀전'), findsOneWidget);
  });

  testWidgets('개인전이면 자리도 차지하지 않는다', (tester) async {
    await _pump(tester, team: false);
    expect(find.text('팀전'), findsNothing);
    expect(find.text('개인전'), findsNothing);
    expect(tester.getSize(find.byType(LeagueModeBadge)), Size.zero);
  });
}
