import 'dart:ui' show Tristate;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_icon_size.dart';
import 'package:fishing_competition/core/theme/app_radius.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_button.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

Widget wrap(Widget child, {double? width, double textScale = 1.0}) =>
    MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Center(
            // 느슨한 maxWidth 로 준다. SizedBox(width:) 는 타이트 제약이라
            // 자식이 무조건 그 폭이 되어 fullWidth 기본값을 검증할 수 없다.
            // 타이트 제약은 아래 별도 테스트가 다룬다.
            child: width == null
                ? child
                : ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: width),
                    child: child,
                  ),
          ),
        ),
      ),
    );

/// 버튼 배경을 그리는 DecoratedBox 의 색.
Color? bgOf(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: find.byType(AppButton),
          matching: find.byType(DecoratedBox),
        )
        .first,
  );
  return (box.decoration as BoxDecoration).color;
}

/// [of] 안에 있는 AppTappable 의 최상위 Opacity. 텍스트에서 올라가며 찾으면
/// 스피너 내부 Opacity 를 집을 수 있어, AppTappable 에서 내려가며 찾는다.
double _opacityOf(WidgetTester tester, Finder of) {
  final tappable =
      find
          .ancestor(of: of, matching: find.byType(AppTappable))
          .evaluate()
          .isNotEmpty
      ? find.ancestor(of: of, matching: find.byType(AppTappable)).first
      : find.descendant(of: of, matching: find.byType(AppTappable)).first;
  return tester
      .widget<Opacity>(
        find.descendant(of: tappable, matching: find.byType(Opacity)).first,
      )
      .opacity;
}

/// 라벨 Text 의 전경색.
Color? _fgOf(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label)).style?.color;

void main() {
  group('높이 — 52/44/36 에서 48/40/32 로', () {
    test('heightOf 가 새 값을 돌려준다', () {
      expect(AppButton.heightOf(AppButtonSize.lg), 48.0);
      expect(AppButton.heightOf(AppButtonSize.md), 40.0);
      expect(AppButton.heightOf(AppButtonSize.sm), 32.0);
    });

    testWidgets('렌더된 높이가 토큰과 일치한다', (tester) async {
      for (final (s, h) in [
        (AppButtonSize.lg, 48.0),
        (AppButtonSize.md, 40.0),
        (AppButtonSize.sm, 32.0),
      ]) {
        await tester.pumpWidget(
          wrap(AppButton(label: '저장', size: s, onPressed: () {})),
        );
        expect(
          tester.getSize(find.byType(AppButton)).height,
          h,
          reason: '$s 의 높이가 $h 가 아니다',
        );
      }
    });
  });

  group('fullWidth — 기본값을 true 에서 false 로 뒤집는다', () {
    testWidgets('기본값은 false 다 — 전체폭이 아니다', (tester) async {
      await tester.pumpWidget(
        wrap(AppButton(label: '저장', onPressed: () {}), width: 300),
      );
      expect(tester.getSize(find.byType(AppButton)).width, lessThan(300.0));
    });

    testWidgets('fullWidth true 면 부모 폭을 채운다', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(label: '저장', fullWidth: true, onPressed: () {}),
          width: 300,
        ),
      );
      expect(tester.getSize(find.byType(AppButton)).width, 300.0);
    });
  });

  group('variant — 빨간 채움을 폐기한다', () {
    testWidgets('primary 는 accent 채움이다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(label: '저장', onPressed: () {})));
      expect(bgOf(tester), AppColors.accent);
    });

    testWidgets('secondary 는 surface2 채움이고 테두리가 없다', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(
            label: '취소',
            variant: AppButtonVariant.secondary,
            onPressed: () {},
          ),
        ),
      );
      expect(bgOf(tester), AppColors.surface2);

      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(AppButton),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect((box.decoration as BoxDecoration).border, isNull);
    });

    testWidgets('quiet 는 배경이 투명하다', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(
            label: '취소',
            variant: AppButtonVariant.quiet,
            onPressed: () {},
          ),
        ),
      );
      expect(bgOf(tester), Colors.transparent);
    });

    testWidgets('danger 는 중성 면에 라벨만 빨강이다 — 빨강 1겹', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(
            label: '삭제',
            variant: AppButtonVariant.danger,
            onPressed: () {},
          ),
        ),
      );

      // 면을 깐다. 배경이 없으면 검은 바탕에서 글자만 떠 있어 버튼으로
      // 읽히지 않는다. 빨강은 글자 한 겹 그대로다.
      expect(bgOf(tester), AppColors.surface2);
      final text = tester.widget<Text>(find.text('삭제'));
      expect(text.style?.color, AppColors.danger);
    });

    testWidgets('dangerSolid 만 면 채움이다 — 최종 확인 다이얼로그 전용', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(
            label: '삭제',
            variant: AppButtonVariant.dangerSolid,
            onPressed: () {},
          ),
        ),
      );
      expect(bgOf(tester), AppColors.dangerSolid);
    });
  });

  group('전경색 — 5개 live variant 모두', () {
    for (final (v, fg) in [
      (AppButtonVariant.primary, AppColors.onAccent),
      (AppButtonVariant.secondary, AppColors.textPrimary),
      (AppButtonVariant.quiet, AppColors.textSecondary),
      (AppButtonVariant.danger, AppColors.danger),
      (AppButtonVariant.dangerSolid, AppColors.onDanger),
    ]) {
      testWidgets('$v 의 라벨 색', (tester) async {
        await tester.pumpWidget(
          wrap(AppButton(label: '라벨', variant: v, onPressed: () {})),
        );
        expect(_fgOf(tester, '라벨'), fg);
      });
    }

    testWidgets('아이콘도 같은 전경색이다', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(
            label: '삭제',
            icon: Icons.copy,
            variant: AppButtonVariant.dangerSolid,
            onPressed: () {},
          ),
        ),
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.copy)).color,
        AppColors.onDanger,
      );
    });
  });

  group('폐기 variant — 이름은 남기고 새 동작을 한다', () {
    testWidgets('ghost 는 quiet 처럼 투명 배경이다', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(
            label: '취소',
            // ignore: deprecated_member_use_from_same_package
            variant: AppButtonVariant.ghost,
            onPressed: () {},
          ),
        ),
      );
      expect(bgOf(tester), Colors.transparent);
    });

    testWidgets('outline 은 secondary 처럼 면 채움이고 테두리가 없다', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(
            label: '확인',
            // ignore: deprecated_member_use_from_same_package
            variant: AppButtonVariant.outline,
            onPressed: () {},
          ),
        ),
      );
      expect(bgOf(tester), AppColors.surface2);
    });

    testWidgets('destructive 는 빨간 채움이 아니라 danger 처럼 텍스트만 빨강이다', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(
            label: '삭제',
            // ignore: deprecated_member_use_from_same_package
            variant: AppButtonVariant.destructive,
            onPressed: () {},
          ),
        ),
      );

      expect(bgOf(tester), AppColors.surface2);
      expect(
        tester.widget<Text>(find.text('삭제')).style?.color,
        AppColors.danger,
      );
    });
  });

  group('상태', () {
    testWidgets('탭하면 onPressed 가 호출된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        wrap(AppButton(label: '저장', onPressed: () => taps++)),
      );

      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });

    testWidgets('onPressed null 이면 탭이 무시되고 0.45 로 페이드된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        wrap(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppButton(label: '저장', onPressed: null),
              // 같은 화면의 활성 버튼이 대조군이다.
              AppButton(label: '확인', onPressed: () => taps++),
            ],
          ),
        ),
      );

      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(taps, 0);
      expect(_opacityOf(tester, find.text('저장')), 0.45);

      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(_opacityOf(tester, find.text('확인')), 1.0);
    });

    // 로딩은 "작업 중"이지 "꺼짐"이 아니다 — 탭만 막고 페이드는 없다.
    testWidgets('loading 버튼은 페이드하지 않는다 (1.0), onPressed null 은 0.45', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(AppButton(label: '저장', loading: true, onPressed: () {})),
      );
      expect(_opacityOf(tester, find.byType(AppButton)), 1.0);

      await tester.pumpWidget(
        wrap(const AppButton(label: '저장', onPressed: null)),
      );
      expect(_opacityOf(tester, find.byType(AppButton)), 0.45);
    });

    testWidgets('AppTappable 을 경유한다 — 눌림 반응이 단일 소스를 따른다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(label: '저장', onPressed: () {})));
      expect(find.byType(AppTappable), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
    });

    testWidgets('loading 이면 라벨 대신 스피너가 나온다', (tester) async {
      await tester.pumpWidget(
        wrap(AppButton(label: '저장', loading: true, onPressed: () {})),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('저장'), findsNothing);
    });

    testWidgets('loading 이면 탭이 무시된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        wrap(AppButton(label: '저장', loading: true, onPressed: () => taps++)),
      );

      await tester.tap(find.byType(AppButton));
      // 스피너가 무한 애니메이션이라 pumpAndSettle 은 타임아웃한다.
      await tester.pump(const Duration(milliseconds: 200));

      expect(taps, 0);
    });

    // Review Focus 3
    testWidgets('loading 과 onPressed null 이 동시면 loading 이 이긴다', (tester) async {
      await tester.pumpWidget(
        wrap(const AppButton(label: '저장', loading: true, onPressed: null)),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('저장'), findsNothing);
    });
  });

  group('아이콘 — 예외 3가지만 허용하되 기능은 유지한다', () {
    testWidgets('icon 을 주면 라벨 왼쪽에 나온다', (tester) async {
      await tester.pumpWidget(
        wrap(AppButton(label: '복사', icon: Icons.copy, onPressed: () {})),
      );

      expect(find.byIcon(Icons.copy), findsOneWidget);
      expect(
        tester.getCenter(find.byIcon(Icons.copy)).dx,
        lessThan(tester.getCenter(find.text('복사')).dx),
      );
    });

    testWidgets('icon 크기가 크기별 AppIconSize 토큰과 정확히 같다', (tester) async {
      for (final (sz, expected) in [
        (AppButtonSize.sm, AppIconSize.sm),
        (AppButtonSize.md, AppIconSize.md),
        (AppButtonSize.lg, AppIconSize.md),
      ]) {
        await tester.pumpWidget(
          wrap(
            AppButton(
              label: '복사',
              icon: Icons.copy,
              size: sz,
              onPressed: () {},
            ),
          ),
        );
        expect(
          tester.widget<Icon>(find.byIcon(Icons.copy)).size,
          expected,
          reason: '$sz',
        );
      }
    });

    testWidgets('icon 이 없으면 라벨만 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(label: '저장', onPressed: () {})));
      expect(find.byType(Icon), findsNothing);
    });
  });

  group('radius — 토큰 5종만 쓴다', () {
    testWidgets('lg/md 는 AppRadius.md, sm 은 AppRadius.sm 이다', (tester) async {
      for (final (s, r) in [
        (AppButtonSize.lg, AppRadius.md),
        (AppButtonSize.md, AppRadius.md),
        (AppButtonSize.sm, AppRadius.sm),
      ]) {
        await tester.pumpWidget(
          wrap(AppButton(label: '저장', size: s, onPressed: () {})),
        );

        final box = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byType(AppButton),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        final br =
            (box.decoration as BoxDecoration).borderRadius as BorderRadius;
        expect(br.topLeft.x, r, reason: '$s 의 radius 가 $r 이 아니다');
      }
    });
  });

  group('긴 라벨 / 글자 확대 — 실제 사용자 입력 조건', () {
    // Review Focus 1
    testWidgets('긴 한글 라벨이 좁은 폭에서 오버플로우하지 않고 한 줄 ellipsis 된다', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(
            label: '참가 신청을 취소하고 리그에서 완전히 나가기',
            fullWidth: true,
            onPressed: () {},
          ),
          width: 140,
        ),
      );

      expect(tester.takeException(), isNull);

      final text = tester.widget<Text>(find.text('참가 신청을 취소하고 리그에서 완전히 나가기'));
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    // Review Focus 2
    testWidgets('글자 크기 2.0배에서도 라벨이 잘리지 않는다 — 높이가 늘어난다', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(label: '저장', fullWidth: true, onPressed: () {}),
          width: 300,
          textScale: 2.0,
        ),
      );

      expect(tester.takeException(), isNull);
      // 48px 고정이면 30px 글자가 잘린다. 높이가 늘어나야 한다.
      expect(
        tester.getSize(find.byType(AppButton)).height,
        greaterThan(AppButton.heightOf(AppButtonSize.lg)),
      );
    });

    testWidgets('글자 크기 1.0배에서는 높이가 토큰 그대로다', (tester) async {
      await tester.pumpWidget(
        wrap(AppButton(label: '저장', onPressed: () {}), textScale: 1.0),
      );
      expect(tester.getSize(find.byType(AppButton)).height, 48.0);
    });
  });

  group('제약 / 눌림 — AppTappable 위임 검증', () {
    testWidgets('타이트 폭 부모에서 fullWidth false 도 부모 폭을 따른다', (tester) async {
      // 타이트 제약이면 Row 가 min 이어도 부모가 강제한 폭이 된다. 그 안에서도
      // 높이 토큰과 오버플로우 없음이 유지돼야 한다.
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox.fromSize(
                size: const Size(200, 48),
                child: AppButton(label: '저장', onPressed: () {}),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(AppButton)), const Size(200, 48));
    });

    testWidgets('fullWidth loading 이면 스피너가 가운데에 온다', (tester) async {
      await tester.pumpWidget(
        wrap(
          AppButton(
            label: '저장',
            loading: true,
            fullWidth: true,
            onPressed: () {},
          ),
          width: 300,
        ),
      );
      final box = tester.getRect(find.byType(AppButton));
      final spinner = tester.getCenter(find.byType(CircularProgressIndicator));
      expect(spinner.dx, closeTo(box.center.dx, 0.5));
    });

    testWidgets('누르고 있으면 scale 이 줄어든다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(label: '저장', onPressed: () {})));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(AppButton)),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 60));

      final t = tester.widget<Transform>(
        find
            .descendant(
              of: find.byType(AppTappable),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(t.transform.storage[0], lessThan(1.0));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('sm 버튼 렌더 높이가 44 로 확장되지 않는다 (minHitSize 0)', (tester) async {
      await tester.pumpWidget(
        wrap(AppButton(label: '저장', size: AppButtonSize.sm, onPressed: () {})),
      );
      expect(tester.getSize(find.byType(AppButton)).height, 32.0);
    });
  });

  group('시맨틱 — 버튼 역할과 활성 상태', () {
    testWidgets('onPressed 가 있으면 활성 버튼으로 노출된다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(label: '저장', onPressed: () {})));
      expect(
        tester.getSemantics(find.bySemanticsLabel('저장')),
        matchesSemantics(
          label: '저장',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          isFocusable: false,
        ),
      );
    });

    testWidgets('onPressed 가 null 이면 비활성 버튼으로 노출된다', (tester) async {
      await tester.pumpWidget(wrap(const AppButton(label: '저장', onPressed: null)));
      final node = tester.getSemantics(find.bySemanticsLabel('저장'));
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isEnabled, Tristate.isFalse);
    });
  });
}
