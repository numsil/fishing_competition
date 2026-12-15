import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_text_field.dart';

Widget _host(Widget field) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Center(child: SizedBox(width: 300, child: field)),
      ),
    );

void main() {
  // 2026-12-15 조과 입력 정리: 측정값 칸은 숫자를 크게, 단위는 칸 안에 둔다.
  // 'cm' 가 제목과 칸 옆에 두 번 나오고, 칸이 상자 안의 상자였던 것을 고친다.
  testWidgets('단위는 칸 안 오른쪽에 늘 보인다 (비어 있고 포커스가 없어도)',
      (tester) async {
    await tester.pumpWidget(_host(const AppTextField(hint: '길이', unit: 'cm')));

    expect(find.text('cm'), findsOneWidget);
    final field = tester.getRect(find.byType(TextField));
    final unit = tester.getCenter(find.text('cm'));
    expect(field.contains(unit), isTrue);
    expect(unit.dx, greaterThan(field.center.dx));
  });

  testWidgets('xl 은 h1, lg 는 h2 크기로 숫자와 안내 글씨를 그린다', (tester) async {
    for (final (size, px) in [
      (AppTextFieldSize.xl, 28.0),
      (AppTextFieldSize.lg, 20.0),
    ]) {
      await tester.pumpWidget(
          _host(AppTextField(hint: '0.0', size: size, unit: 'cm')));

      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.style.fontSize, px, reason: '$size 숫자');
      final tf = tester.widget<TextField>(find.byType(TextField));
      expect(tf.decoration!.hintStyle!.fontSize, px, reason: '$size 안내 글씨');
    }
  });

  testWidgets('큰 칸의 안내 글씨는 칸 바탕과 다른 색이다', (tester) async {
    // 전에는 안내 글씨가 칸 바탕(surface3)과 같은 색이라 아예 안 보였다.
    await tester.pumpWidget(
        _host(const AppTextField(hint: '0.0', size: AppTextFieldSize.xl)));

    final tf = tester.widget<TextField>(find.byType(TextField));
    expect(tf.decoration!.hintStyle!.color, AppColors.textHint);
    expect(tf.decoration!.hintStyle!.color, isNot(AppColors.surface3));
  });

  test('unit 과 suffixIcon 은 함께 줄 수 없다', () {
    expect(
      () => AppTextField(unit: 'cm', suffixIcon: const SizedBox()),
      throwsAssertionError,
    );
  });
}
