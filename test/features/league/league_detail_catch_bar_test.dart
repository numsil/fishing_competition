import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_button.dart';
import 'package:fishing_competition/features/league/data/league_detail_tabs.dart';
import 'package:fishing_competition/features/league/data/league_end_time.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_detail_screen.dart';

/// 진행중 리그 상세의 하단. 무엇을 그릴지는 `catchBarMode` 가 정하고
/// (league_detail_tabs_test), 여기서는 정해진 대로 그리는지만 본다.
final _now = DateTime(2026, 12, 22, 15);

final _league = League(
  id: 'L1',
  hostId: 'H1',
  title: '대회',
  location: '백곡지',
  startTime: DateTime(2026, 12, 22, 6),
  endTime: DateTime(2026, 12, 22, 14),
  status: 'in_progress',
  autoEndAt: DateTime(2026, 12, 22, 23, 59),
  createdAt: DateTime(2026, 12, 1),
);

Future<void> _pump(WidgetTester tester, CatchBarMode mode,
    {VoidCallback? onCapture}) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    home: Scaffold(
      body: const SizedBox.shrink(),
      bottomNavigationBar: leagueCatchBar(
        mode: mode,
        league: _league,
        now: _now,
        onCapture: onCapture ?? () {},
      ),
    ),
  ));
}

void main() {
  testWidgets('끝나기 전에는 조과 사진 등록 버튼이 있고 누르면 찍기로 간다', (tester) async {
    var captured = 0;
    await _pump(tester, CatchBarMode.captureButton,
        onCapture: () => captured++);

    expect(find.text('조과 사진 등록'), findsOneWidget);
    await tester.tap(find.text('조과 사진 등록'));
    // 공용 버튼의 눌림 효과가 짧은 타이머를 쓴다 — 끝까지 돌려야 시험이 닫힌다.
    await tester.pumpAndSettle();
    expect(captured, 1);
  });

  testWidgets('끝나는 시각이 지나면 버튼 대신 한 줄 안내', (tester) async {
    await _pump(tester, CatchBarMode.pastEndNotice);

    expect(find.text(pastEndNotice(_league.autoEndAt, _now)), findsOneWidget);
    expect(find.text('조과 사진 등록'), findsNothing);
    expect(find.byType(AppButton), findsNothing);
  });

  testWidgets('참가자가 아니면 아무것도 없다', (tester) async {
    await _pump(tester, CatchBarMode.none);

    expect(find.text('조과 사진 등록'), findsNothing);
    expect(find.text(pastEndNotice(_league.autoEndAt, _now)), findsNothing);
    expect(find.byType(AppButton), findsNothing);
  });
}
