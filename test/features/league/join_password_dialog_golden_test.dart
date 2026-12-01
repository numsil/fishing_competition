import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/league/presentation/widgets/join_password_dialog.dart';

/// 참가 비밀번호 창을 PNG 로 떨어뜨린다.
///
/// 이 창은 입력칸 하나에 화면 높이를 전부 쓰고 있었다 (AppTextField 의
/// Column 이 mainAxisSize 를 안 줘서 세로를 다 먹었다). 눈으로 보지 않으면
/// 같은 일이 또 생긴다.
///
///   flutter test --update-goldens test/features/league/join_password_dialog_golden_test.dart
void main() {
  testWidgets('참가 비밀번호 창 — 다크', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 700 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showJoinPasswordDialog(context),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(Dialog),
      matchesGoldenFile('goldens/join_password_dialog.png'),
    );
  });

  testWidgets('빈 값이면 참가를 누를 수 없다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showJoinPasswordDialog(context),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();

    // 빈 값: 눌러도 창이 닫히지 않는다.
    await tester.tap(find.text('참가'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '1818');
    await tester.pumpAndSettle();
    await tester.tap(find.text('참가'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });
}
