import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/widgets/app_snack_bar.dart';
import 'package:fishing_competition/core/widgets/confirm_dialog.dart';
import 'package:fishing_competition/core/widgets/slide_to_confirm.dart';

/// WCAG 2.1 상대 휘도.
double _luminance(Color c) {
  double ch(int v) {
    final s = v / 255.0;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * ch((c.r * 255).round()) +
      0.7152 * ch((c.g * 255).round()) +
      0.0722 * ch((c.b * 255).round());
}

/// WCAG 2.1 명암비. 1.0 ~ 21.0.
double contrastRatio(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('Surface — 테두리 없이 깊이를 만들려면 3단이 서로 구분돼야 한다', () {
    test('bg < surface1 < surface2 < surface3 순으로 밝아진다', () {
      expect(_luminance(AppColors.bg), lessThan(_luminance(AppColors.surface1)));
      expect(_luminance(AppColors.surface1), lessThan(_luminance(AppColors.surface2)));
      expect(_luminance(AppColors.surface2), lessThan(_luminance(AppColors.surface3)));
    });

    test('인접 단끼리 휘도가 1.5배 이상 차이난다 — 테두리 없이도 경계가 보인다', () {
      // WCAG 명암비는 어두운 면끼리 비교할 때 쓸 수 없다. 공식의 +0.05
      // 항이 저휘도에서 지배해 모든 다크 ladder 가 1.0~1.15 로 압축된다
      // (GitHub dark 1.094, Linear 1.073 도 같은 범위다). 어두운 면의
      // 분리를 보는 지표는 휘도 배율이다.
      final ladder = [
        AppColors.bg,
        AppColors.surface1,
        AppColors.surface2,
        AppColors.surface3,
      ];
      for (var i = 1; i < ladder.length; i++) {
        final ratio = _luminance(ladder[i]) / _luminance(ladder[i - 1]);
        expect(ratio, greaterThanOrEqualTo(1.5),
            reason: '${i - 1}단 → $i단 휘도 배율이 ${ratio.toStringAsFixed(2)}x 다. '
                '1.5x 미만이면 테두리 없이 구분되지 않는다');
      }
    });

    test('가장 밝은 surface3 도 textSecondary 보다 어둡다 — 면이 글자를 덮지 않는다', () {
      expect(_luminance(AppColors.surface3),
          lessThan(_luminance(AppColors.textSecondary)));
    });
  });

  group('Text — WCAG AA (4.5:1)', () {
    test('textPrimary는 3개 surface 위에서 AAA(7:1) 이상', () {
      for (final bg in [AppColors.bg, AppColors.surface1, AppColors.surface2]) {
        expect(contrastRatio(AppColors.textPrimary, bg), greaterThanOrEqualTo(7.0));
      }
    });

    test('textSecondary는 3개 surface 위에서 AA(4.5:1) 이상', () {
      for (final bg in [AppColors.bg, AppColors.surface1, AppColors.surface2]) {
        expect(contrastRatio(AppColors.textSecondary, bg), greaterThanOrEqualTo(4.5));
      }
    });

    test('textHint 는 입력 필드 면(surface3) 위에서 AA 이상 — placeholder 가 읽혀야 한다', () {
      // InputDecorationTheme.fillColor 가 surface3, hintStyle 이 textHint 다.
      // 면을 밝히면 이 쌍이 먼저 무너지므로 수치로 고정한다.
      expect(contrastRatio(AppColors.textHint, AppColors.surface3),
          greaterThanOrEqualTo(4.5));
      // textSecondary 로 되돌리면 미달한다는 사실도 함께 고정한다.
      expect(contrastRatio(AppColors.textSecondary, AppColors.surface3),
          lessThan(4.5));
    });

    test('textTertiary는 bg 위에서만 AA를 통과한다 — 카드 안에서는 쓰지 않는다', () {
      expect(contrastRatio(AppColors.textTertiary, AppColors.bg),
          greaterThanOrEqualTo(4.5));
      // surface1/2 위에서는 미달한다. 이 사실을 테스트로 고정해 오용을 막는다.
      expect(contrastRatio(AppColors.textTertiary, AppColors.surface1),
          lessThan(4.5));
    });
  });

  group('Accent / Semantic', () {
    test('accent는 bg 위에서 AA 이상이고, onAccent는 accent 위에서 AA 이상', () {
      expect(contrastRatio(AppColors.accent, AppColors.bg), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(AppColors.onAccent, AppColors.accent),
          greaterThanOrEqualTo(4.5));
    });

    test('danger는 3개 surface 위에서 AA 이상 — 텍스트로 쓰는 색이므로', () {
      for (final bg in [AppColors.bg, AppColors.surface1, AppColors.surface2]) {
        expect(contrastRatio(AppColors.danger, bg), greaterThanOrEqualTo(4.5));
      }
    });

    test('dangerSolid 위의 onDanger 가 AA 이상 — AppButton·ConfirmDialog·SlideToConfirm 이 의존', () {
      expect(contrastRatio(AppColors.onDanger, AppColors.dangerSolid),
          greaterThanOrEqualTo(4.5));
    });

    test('danger는 dangerSolid보다 밝다 — 어두운 배경에서 텍스트로 읽히려면', () {
      expect(_luminance(AppColors.danger),
          greaterThan(_luminance(AppColors.dangerSolid)));
    });

    test('success는 accent와 동일하다 — spec 4.1에서 통합 결정', () {
      expect(AppColors.success, AppColors.accent);
    });
  });

  group('폐기 토큰 — 이름은 남기고 값은 새 토큰을 가리킨다', () {
    test('구 surface 토큰이 새 값을 가리킨다', () {
      expect(AppColors.darkBg, AppColors.bg);
      expect(AppColors.darkSurface, AppColors.surface1);
      expect(AppColors.darkSurface2, AppColors.surface2);
    });

    test('구 텍스트 토큰이 새 값을 가리킨다', () {
      expect(AppColors.darkText, AppColors.textPrimary);
      expect(AppColors.darkTextSub, AppColors.textSecondary);
    });

    test('구 error가 danger를 가리킨다 — 빨강 진동 제거가 45개 화면에 즉시 적용된다', () {
      expect(AppColors.error, AppColors.danger);
    });

    test('구 divider가 surface3을 가리킨다', () {
      expect(AppColors.darkDivider, AppColors.surface3);
    });
  });

  group('채움 위의 글자 — 시맨틱 토큰을 면으로 쓰지 않는다', () {
    // danger/accent 등은 어두운 면 위의 "글자색"이다. 이걸 면으로 쓰고 흰 글자를
    // 얹으면 1.3~2.6:1 로 무너진다. 아래는 실제 위젯이 칠하는 색을 읽어 검증한다.
    const dangerLike = [
      AppColors.danger,
      AppColors.error,
      AppColors.live,
      AppColors.liveRed,
    ];

    testWidgets('ConfirmDialog 확인 버튼 면 위 글자가 AA 이상 — 기본값과 호출부가 넘기는 빨강 모두',
        (tester) async {
      for (final c in <Color?>[null, ...dangerLike]) {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: ConfirmDialog(
                title: '삭제', content: '내용', confirmText: '확인', confirmColor: c),
          ),
        ));
        final btn = tester.widget<TextButton>(
            find.widgetWithText(TextButton, '확인'));
        final bg = btn.style!.backgroundColor!.resolve({})!;
        final fg = btn.style!.foregroundColor!.resolve({})!;
        expect(bg, AppColors.dangerSolid, reason: 'confirmColor=$c');
        expect(contrastRatio(fg, bg), greaterThanOrEqualTo(4.5),
            reason: 'confirmColor=$c');
      }
    });

    testWidgets('SlideToConfirm 썸 면 위 아이콘이 AA 이상 — 기본값과 danger 를 넘길 때',
        (tester) async {
      for (final c in <Color?>[null, ...dangerLike]) {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: SlideToConfirm(label: '밀어서 삭제', color: c, onConfirmed: () {}),
          ),
        ));
        final thumb = tester.widget<AnimatedContainer>(
            find.byType(AnimatedContainer).first);
        final bg = (thumb.decoration! as BoxDecoration).color!;
        final icon = tester.widget<Icon>(find
            .descendant(
                of: find.byType(AnimatedContainer), matching: find.byType(Icon))
            .first);
        expect(bg, AppColors.dangerSolid, reason: 'color=$c');
        expect(contrastRatio(icon.color!, bg), greaterThanOrEqualTo(4.5),
            reason: 'color=$c');
      }
    });

    for (final kind in ['success', 'error', 'warning', 'info']) {
      testWidgets('AppSnackBar.$kind — 글자와 아이콘이 면(surface2) 위에서 AA 이상',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () {
                  switch (kind) {
                    case 'success':
                      AppSnackBar.success(context, '메시지');
                    case 'error':
                      AppSnackBar.error(context, '메시지');
                    case 'warning':
                      AppSnackBar.warning(context, '메시지');
                    default:
                      AppSnackBar.info(context, '메시지');
                  }
                },
                child: const Text('go'),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('go'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        final box = tester.widget<Container>(find
            .ancestor(of: find.text('메시지'), matching: find.byType(Container))
            .first);
        final bg = (box.decoration! as BoxDecoration).color!;
        final text = tester.widget<Text>(find.text('메시지'));
        final icon = tester.widget<Icon>(find.byType(Icon));
        expect(bg, AppColors.surface2);
        expect(contrastRatio(text.style!.color!, bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(icon.color!, bg), greaterThanOrEqualTo(4.5));

        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
      });
    }
  });

  group('팀 색상 — DB에 저장되는 키라 변경 금지', () {
    test('키 6개와 순서가 그대로다', () {
      expect(AppColors.teamColors.keys.toList(),
          ['red', 'blue', 'green', 'amber', 'purple', 'pink']);
    });

    test('값이 그대로다', () {
      expect(AppColors.teamColors['red'], const Color(0xFFE8674B));
      expect(AppColors.teamColors['pink'], const Color(0xFFE86BA8));
    });
  });
}
