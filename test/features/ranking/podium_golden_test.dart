import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/features/ranking/data/ranking_repository.dart';
import 'package:fishing_competition/features/ranking/presentation/screens/ranking_screen.dart';

/// 포디움을 그려서 PNG 로 떨어뜨린다.
///
/// 화면 전체는 로그인과 네트워크가 있어야 떠서, 디자인을 눈으로 볼 방법이
/// 없었다. 그래서 보지 않고 고치는 일이 반복됐다. 이 테스트는 실제 위젯을
/// 실제 값으로 그려 파일로 남긴다 — 사람이든 모델이든 열어 보면 된다.
///
///   flutter test --update-goldens test/features/ranking/podium_golden_test.dart
void main() {
  testWidgets('포디움 — 다크', (tester) async {
    await _pump(tester, isDark: true);
    await expectLater(
      find.byType(ScorePodiumPreview),
      matchesGoldenFile('goldens/podium_dark.png'),
    );
  });

  testWidgets('포디움 — 라이트', (tester) async {
    await _pump(tester, isDark: false);
    await expectLater(
      find.byType(ScorePodiumPreview),
      matchesGoldenFile('goldens/podium_light.png'),
    );
  });
}

Future<void> _pump(WidgetTester tester, {required bool isDark}) async {
  // 실제 화면과 같은 값 — 1위만 마스터(5000점 이상)라 링이 돈다.
  final entries = [
    ScoreRankingEntry(userId: 'u1', username: '입질가즘', score: 5473),
    ScoreRankingEntry(userId: 'u2', username: '느븐이', score: 2495),
    ScoreRankingEntry(userId: 'u3', username: '빌런', score: 1422),
  ];

  tester.view.physicalSize = const Size(390 * 3, 400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: isDark ? AppColors.bg : AppColors.lightBg,
        body: Padding(
          // 랭킹 화면의 ListView 가 주는 좌우 여백과 같다.
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Align(
            alignment: Alignment.topCenter,
            child: ScorePodiumPreview(entries: entries, isDark: isDark),
          ),
        ),
      ),
    ),
  );
  // 링 애니메이션이 한 바퀴 돌기 전 한 프레임을 고정한다.
  await tester.pump(const Duration(milliseconds: 600));
}
