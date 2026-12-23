import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fishing_competition/core/presentation/widgets/long_press_hint.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';

void main() {
  test('takeLongPressHintTurn: 처음 true, 두 번째 false', () async {
    SharedPreferences.setMockInitialValues({});

    expect(await takeLongPressHintTurn(), isTrue);
    expect(await takeLongPressHintTurn(), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('catch_box.long_press_hint_seen'), isTrue);
  });

  test('takeLongPressHintTurn: 이미 본 기록이 있으면 false', () async {
    SharedPreferences.setMockInitialValues(
        {'catch_box.long_press_hint_seen': true});

    expect(await takeLongPressHintTurn(), isFalse);
  });

  testWidgets('말풍선은 안내 문구를 보여 주고, 누르면 닫힌다', (tester) async {
    var dismissed = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Center(child: LongPressHint(onDismiss: () => dismissed++)),
      ),
    ));

    expect(find.text('길게 누르면 바로 촬영'), findsOneWidget);
    await tester.tap(find.text('길게 누르면 바로 촬영'));
    await tester.pumpAndSettle(); // 눌림 효과 타이머를 흘려 보낸다
    expect(dismissed, 1);
  });
}
