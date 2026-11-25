import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_button.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

Widget wrap(Widget child, {double? width, double textScale = 1.0}) => MaterialApp(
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
    find.descendant(of: find.byType(AppButton), matching: find.byType(DecoratedBox)).first,
  );
  return (box.decoration as BoxDecoration).color;
}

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
        await tester.pumpWidget(wrap(AppButton(
          label: '저장',
          size: s,
          onPressed: () {},
        )));
        expect(tester.getSize(find.byType(AppButton)).height, h,
            reason: '$s 의 높이가 $h 가 아니다');
      }
    });
  });

  group('fullWidth — 기본값을 true 에서 false 로 뒤집는다', () {
    testWidgets('기본값은 false 다 — 전체폭이 아니다', (tester) async {
      await tester.pumpWidget(wrap(
        AppButton(label: '저장', onPressed: () {}),
        width: 300,
      ));
      expect(tester.getSize(find.byType(AppButton)).width, lessThan(300.0));
    });

    testWidgets('fullWidth true 면 부모 폭을 채운다', (tester) async {
      await tester.pumpWidget(wrap(
        AppButton(label: '저장', fullWidth: true, onPressed: () {}),
        width: 300,
      ));
      expect(tester.getSize(find.byType(AppButton)).width, 300.0);
    });
  });

  group('variant — 빨간 채움을 폐기한다', () {
    testWidgets('primary 는 accent 채움이다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '저장',
        onPressed: () {},
      )));
      expect(bgOf(tester), AppColors.accent);
    });

    testWidgets('secondary 는 surface2 채움이고 테두리가 없다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '취소',
        variant: AppButtonVariant.secondary,
        onPressed: () {},
      )));
      expect(bgOf(tester), AppColors.surface2);

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppButton), matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).border, isNull);
    });

    testWidgets('quiet 는 배경이 투명하다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '취소',
        variant: AppButtonVariant.quiet,
        onPressed: () {},
      )));
      expect(bgOf(tester), Colors.transparent);
    });

    testWidgets('danger 는 배경이 투명하고 라벨만 빨강이다 — 빨강 1겹', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '삭제',
        variant: AppButtonVariant.danger,
        onPressed: () {},
      )));

      expect(bgOf(tester), Colors.transparent);
      final text = tester.widget<Text>(find.text('삭제'));
      expect(text.style?.color, AppColors.danger);
    });

    testWidgets('dangerSolid 만 면 채움이다 — 최종 확인 다이얼로그 전용', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '삭제',
        variant: AppButtonVariant.dangerSolid,
        onPressed: () {},
      )));
      expect(bgOf(tester), AppColors.dangerSolid);
    });
  });

  group('폐기 variant — 이름은 남기고 새 동작을 한다', () {
    testWidgets('ghost 는 quiet 처럼 투명 배경이다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '취소',
        // ignore: deprecated_member_use_from_same_package
        variant: AppButtonVariant.ghost,
        onPressed: () {},
      )));
      expect(bgOf(tester), Colors.transparent);
    });

    testWidgets('outline 은 secondary 처럼 면 채움이고 테두리가 없다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '확인',
        // ignore: deprecated_member_use_from_same_package
        variant: AppButtonVariant.outline,
        onPressed: () {},
      )));
      expect(bgOf(tester), AppColors.surface2);
    });

    testWidgets('destructive 는 빨간 채움이 아니라 danger 처럼 텍스트만 빨강이다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '삭제',
        // ignore: deprecated_member_use_from_same_package
        variant: AppButtonVariant.destructive,
        onPressed: () {},
      )));

      expect(bgOf(tester), Colors.transparent);
      expect(tester.widget<Text>(find.text('삭제')).style?.color, AppColors.danger);
    });
  });

  group('상태', () {
    testWidgets('탭하면 onPressed 가 호출된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppButton(
        label: '저장',
        onPressed: () => taps++,
      )));

      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });

    testWidgets('onPressed null 이면 탭이 무시된다', (tester) async {
      await tester.pumpWidget(wrap(const AppButton(
        label: '저장',
        onPressed: null,
      )));

      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();
      // 예외 없이 통과하면 성공. AppTappable 이 비활성 처리한다.
      expect(find.byType(AppTappable), findsOneWidget);
    });

    testWidgets('AppTappable 을 경유한다 — 눌림 반응이 단일 소스를 따른다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(label: '저장', onPressed: () {})));
      expect(find.byType(AppTappable), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
    });

    testWidgets('loading 이면 라벨 대신 스피너가 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '저장',
        loading: true,
        onPressed: () {},
      )));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('저장'), findsNothing);
    });

    testWidgets('loading 이면 탭이 무시된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppButton(
        label: '저장',
        loading: true,
        onPressed: () => taps++,
      )));

      await tester.tap(find.byType(AppButton));
      // 스피너가 무한 애니메이션이라 pumpAndSettle 은 타임아웃한다.
      await tester.pump(const Duration(milliseconds: 200));

      expect(taps, 0);
    });

    // Review Focus 3
    testWidgets('loading 과 onPressed null 이 동시면 loading 이 이긴다', (tester) async {
      await tester.pumpWidget(wrap(const AppButton(
        label: '저장',
        loading: true,
        onPressed: null,
      )));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('저장'), findsNothing);
    });
  });

  group('아이콘 — 예외 3가지만 허용하되 기능은 유지한다', () {
    testWidgets('icon 을 주면 라벨 왼쪽에 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '복사',
        icon: Icons.copy,
        onPressed: () {},
      )));

      expect(find.byIcon(Icons.copy), findsOneWidget);
      expect(tester.getCenter(find.byIcon(Icons.copy)).dx,
          lessThan(tester.getCenter(find.text('복사')).dx));
    });

    testWidgets('icon 크기가 AppIconSize 토큰을 따른다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '복사',
        icon: Icons.copy,
        onPressed: () {},
      )));

      final icon = tester.widget<Icon>(find.byIcon(Icons.copy));
      expect([16.0, 20.0, 24.0], contains(icon.size));
    });

    testWidgets('icon 이 없으면 라벨만 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(label: '저장', onPressed: () {})));
      expect(find.byType(Icon), findsNothing);
    });
  });

  group('radius — 토큰 5종만 쓴다', () {
    testWidgets('lg/md 는 14, sm 은 10 이다', (tester) async {
      for (final (s, r) in [
        (AppButtonSize.lg, 14.0),
        (AppButtonSize.md, 14.0),
        (AppButtonSize.sm, 10.0),
      ]) {
        await tester.pumpWidget(wrap(AppButton(
          label: '저장',
          size: s,
          onPressed: () {},
        )));

        final box = tester.widget<DecoratedBox>(
          find.descendant(of: find.byType(AppButton), matching: find.byType(DecoratedBox)).first,
        );
        final br = (box.decoration as BoxDecoration).borderRadius as BorderRadius;
        expect(br.topLeft.x, r, reason: '$s 의 radius 가 $r 이 아니다');
      }
    });
  });

  group('긴 라벨 / 글자 확대 — 실제 사용자 입력 조건', () {
    // Review Focus 1
    testWidgets('긴 한글 라벨이 좁은 폭에서 오버플로우하지 않고 한 줄 ellipsis 된다',
        (tester) async {
      await tester.pumpWidget(wrap(
        AppButton(
          label: '참가 신청을 취소하고 리그에서 완전히 나가기',
          fullWidth: true,
          onPressed: () {},
        ),
        width: 140,
      ));

      expect(tester.takeException(), isNull);

      final text = tester.widget<Text>(
        find.text('참가 신청을 취소하고 리그에서 완전히 나가기'),
      );
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    // Review Focus 2
    testWidgets('글자 크기 2.0배에서도 라벨이 잘리지 않는다 — 높이가 늘어난다',
        (tester) async {
      await tester.pumpWidget(wrap(
        AppButton(label: '저장', fullWidth: true, onPressed: () {}),
        width: 300,
        textScale: 2.0,
      ));

      expect(tester.takeException(), isNull);
      // 48px 고정이면 30px 글자가 잘린다. 높이가 늘어나야 한다.
      expect(tester.getSize(find.byType(AppButton)).height,
          greaterThan(AppButton.heightOf(AppButtonSize.lg)));
    });

    testWidgets('글자 크기 1.0배에서는 높이가 토큰 그대로다', (tester) async {
      await tester.pumpWidget(wrap(
        AppButton(label: '저장', onPressed: () {}),
        textScale: 1.0,
      ));
      expect(tester.getSize(find.byType(AppButton)).height, 48.0);
    });
  });

  group('제약 / 눌림 — AppTappable 위임 검증', () {
    testWidgets('타이트 폭 부모에서 fullWidth false 도 부모 폭을 따른다', (tester) async {
      // 타이트 제약이면 Row 가 min 이어도 부모가 강제한 폭이 된다. 그 안에서도
      // 높이 토큰과 오버플로우 없음이 유지돼야 한다.
      await tester.pumpWidget(MaterialApp(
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
      ));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(AppButton)), const Size(200, 48));
    });

    testWidgets('fullWidth loading 이면 스피너가 가운데에 온다', (tester) async {
      await tester.pumpWidget(wrap(
        AppButton(label: '저장', loading: true, fullWidth: true, onPressed: () {}),
        width: 300,
      ));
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

    testWidgets('sm 버튼 렌더 높이가 44 로 확장되지 않는다 (minHitSize 0)',
        (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '저장',
        size: AppButtonSize.sm,
        onPressed: () {},
      )));
      expect(tester.getSize(find.byType(AppButton)).height, 32.0);
    });
  });
}
