import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_radius.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_card.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(body: Center(child: child)),
    );

/// 스트레치 컬럼 — 카드가 실제로 받는 타이트 폭 제약을 재현한다.
Widget wrapStretch(Widget child) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [child],
        ),
      ),
    );

BoxDecoration decoOf(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.descendant(of: find.byType(AppCard), matching: find.byType(DecoratedBox)).first,
  );
  return box.decoration as BoxDecoration;
}

/// 카드 아래 어떤 DecoratedBox 도 테두리를 갖지 않아야 한다.
/// 첫 박스만 보면 선 박스나 두 번째 데코레이션 층에 그려진 테두리를 놓친다.
void expectNoBorderAnywhere(WidgetTester tester, {String? reason}) {
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(of: find.byType(AppCard), matching: find.byType(DecoratedBox)),
  );
  expect(boxes, isNotEmpty);
  for (final b in boxes) {
    final d = b.decoration;
    expect(d is BoxDecoration && d.border == null, isTrue, reason: reason);
  }
}

Color edgeColorOf(WidgetTester tester) {
  final edgeBox = tester.widget<DecoratedBox>(
    find.descendant(
      of: find.byKey(const Key('app-card-edge')),
      matching: find.byType(DecoratedBox),
    ).first,
  );
  return (edgeBox.decoration as BoxDecoration).color!;
}

void main() {
  group('테두리 금지 — spec 3.2. 와이어프레임처럼 보이던 원인', () {
    testWidgets('plain 에 테두리가 없다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      expect(decoOf(tester).border, isNull);
    });

    testWidgets('7개 variant 모두 테두리가 없다', (tester) async {
      for (final v in AppCardVariant.values) {
        await tester.pumpWidget(wrap(AppCard(variant: v, child: const Text('카드'))));
        expectNoBorderAnywhere(tester, reason: '$v 에 테두리가 있다');
      }
    });

    testWidgets('폐기된 borderColor/borderWidth 를 줘도 테두리를 그리지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        borderColor: AppColors.accent,
        // ignore: deprecated_member_use_from_same_package
        borderWidth: 4,
        child: Text('카드'),
      )));
      expectNoBorderAnywhere(tester);
    });

    testWidgets('폐기된 tintAlpha 를 줘도 tinted 배경이 반투명해지지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        variant: AppCardVariant.tinted,
        // ignore: deprecated_member_use_from_same_package
        tintAlpha: 0.5,
        child: Text('카드'),
      )));
      expect(decoOf(tester).color, AppColors.surface1);
    });

    testWidgets('그림자가 없다 — 깊이는 surface 단계로 표현한다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      expect(decoOf(tester).boxShadow, anyOf(isNull, isEmpty));
    });

    testWidgets('폐기된 boxShadow 를 줘도 그림자를 그리지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        boxShadow: [BoxShadow(color: AppColors.danger, blurRadius: 8)],
        child: Text('카드'),
      )));
      expect(decoOf(tester).boxShadow, anyOf(isNull, isEmpty));
    });
  });

  group('variant — 면으로 구분한다', () {
    testWidgets('plain 은 surface1 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      expect(decoOf(tester).color, AppColors.surface1);
    });

    testWidgets('inset 은 surface2 다 — 카드 안의 박스', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        variant: AppCardVariant.inset,
        child: Text('카드'),
      )));
      expect(decoOf(tester).color, AppColors.surface2);
    });

    testWidgets('accentEdge 는 surface1 배경에 좌측 accent 선이 있다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        variant: AppCardVariant.accentEdge,
        child: Text('카드'),
      )));

      expect(decoOf(tester).color, AppColors.surface1);

      final edge = find.byKey(const Key('app-card-edge'));
      expect(edge, findsOneWidget);
      expect(tester.getSize(edge).width, 3.0);
      expect(edgeColorOf(tester), AppColors.accent);
    });

    testWidgets('선은 카드 좌측 끝에 붙고 높이가 카드와 같다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        variant: AppCardVariant.accentEdge,
        child: Text('카드'),
      )));
      final card = tester.getRect(find.byType(AppCard));
      final edge = tester.getRect(find.byKey(const Key('app-card-edge')));
      expect(edge.left, card.left);
      expect(edge.top, card.top);
      expect(edge.height, card.height);
    });

    testWidgets('dangerEdge 는 좌측 danger 선이다 — 빨강 1겹', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        variant: AppCardVariant.dangerEdge,
        child: Text('거부되었습니다'),
      )));

      // 배경은 중성이어야 한다. 틴트 배경 + 테두리 조합이 과장의 원인이었다.
      expect(decoOf(tester).color, AppColors.surface1);
      expect(edgeColorOf(tester), AppColors.danger);
    });

    testWidgets('plain/inset 에는 좌측 선이 없다', (tester) async {
      for (final v in [AppCardVariant.plain, AppCardVariant.inset]) {
        await tester.pumpWidget(wrap(AppCard(variant: v, child: const Text('카드'))));
        expect(find.byKey(const Key('app-card-edge')), findsNothing, reason: '$v');
      }
    });

    testWidgets('edgeColor 로 선 색을 바꿀 수 있다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        variant: AppCardVariant.accentEdge,
        edgeColor: AppColors.warning,
        child: Text('카드'),
      )));
      expect(edgeColorOf(tester), AppColors.warning);
    });
  });

  group('폐기 variant — 이름은 남기고 새 동작을 한다', () {
    testWidgets('surface 는 plain 처럼 surface1 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        variant: AppCardVariant.surface,
        child: Text('카드'),
      )));
      expect(decoOf(tester).color, AppColors.surface1);
      expect(decoOf(tester).border, isNull);
      expect(find.byKey(const Key('app-card-edge')), findsNothing);
    });

    testWidgets('outlined 는 테두리 대신 surface1 면이 된다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        variant: AppCardVariant.outlined,
        child: Text('카드'),
      )));
      expect(decoOf(tester).color, AppColors.surface1);
      expect(decoOf(tester).border, isNull);
      expect(find.byKey(const Key('app-card-edge')), findsNothing);
    });

    testWidgets('tinted 는 틴트 배경 대신 accentEdge 가 된다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        variant: AppCardVariant.tinted,
        child: Text('카드'),
      )));
      expect(decoOf(tester).color, AppColors.surface1);
      expect(find.byKey(const Key('app-card-edge')), findsOneWidget);
      expect(edgeColorOf(tester), AppColors.accent);
    });
  });

  group('tintColor — 폐기된 tinted 에서만 선 색으로 이어진다', () {
    testWidgets('tinted + tintColor 는 그 색의 선이고 면은 틴트되지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        variant: AppCardVariant.tinted,
        // ignore: deprecated_member_use_from_same_package
        tintColor: AppColors.gold,
        child: Text('카드'),
      )));
      expect(edgeColorOf(tester), AppColors.gold);
      expect(decoOf(tester).color, AppColors.surface1);
    });

    testWidgets('edgeColor 가 tintColor 보다 우선한다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        variant: AppCardVariant.tinted,
        // ignore: deprecated_member_use_from_same_package
        tintColor: AppColors.gold,
        edgeColor: AppColors.danger,
        child: Text('카드'),
      )));
      expect(edgeColorOf(tester), AppColors.danger);
    });

    testWidgets('tinted 에 아무 색도 없으면 accent 다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        variant: AppCardVariant.tinted,
        child: Text('카드'),
      )));
      expect(edgeColorOf(tester), AppColors.accent);
    });

    testWidgets('accentEdge 는 tintColor 를 읽지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        variant: AppCardVariant.accentEdge,
        // ignore: deprecated_member_use_from_same_package
        tintColor: AppColors.gold,
        child: Text('카드'),
      )));
      expect(edgeColorOf(tester), AppColors.accent);
    });
  });

  group('제약 — 카드는 스트레치 컬럼/리스트의 타이트 폭을 받는다', () {
    testWidgets('타이트 폭: 스트레치 컬럼에서 plain 이 전체 폭을 채운다', (tester) async {
      await tester.pumpWidget(wrapStretch(const AppCard(child: Text('카드'))));
      expect(tester.getSize(find.byType(AppCard)).width, 800);
    });

    testWidgets('타이트 폭: 스트레치 컬럼에서 accentEdge 가 전체 폭을 채운다', (tester) async {
      await tester.pumpWidget(wrapStretch(const AppCard(
        variant: AppCardVariant.accentEdge,
        child: Text('카드'),
      )));
      expect(tester.getSize(find.byType(AppCard)).width, 800);
      expect(tester.getSize(find.byKey(const Key('app-card-edge'))).width, 3.0);
    });

    testWidgets('타이트 폭: onTap 이 있어도 전체 폭을 채운다', (tester) async {
      await tester.pumpWidget(wrapStretch(AppCard(
        variant: AppCardVariant.dangerEdge,
        onTap: () {},
        child: const Text('카드'),
      )));
      expect(tester.getSize(find.byType(AppCard)).width, 800);
    });

    testWidgets('느슨한 폭: Center 안의 plain 은 내용 크기다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      final text = tester.getSize(find.text('카드'));
      final card = tester.getSize(find.byType(AppCard));
      expect(card.width, text.width + 32);
      expect(card.height, text.height + 32);
    });

    testWidgets('느슨한 폭: Center 안의 accentEdge 는 내용 + 선 폭이다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        variant: AppCardVariant.accentEdge,
        child: Text('카드'),
      )));
      final text = tester.getSize(find.text('카드'));
      final card = tester.getSize(find.byType(AppCard));
      expect(card.width, text.width + 32 + 3);
      expect(card.height, text.height + 32);
    });

    testWidgets('느슨한 폭: onTap 이 있어도 내용 크기다', (tester) async {
      await tester.pumpWidget(wrap(AppCard(
        onTap: () {},
        child: const Text('카드'),
      )));
      final text = tester.getSize(find.text('카드'));
      expect(tester.getSize(find.byType(AppCard)).width, text.width + 32);
    });

    testWidgets('margin 은 카드 크기에 더해진다', (tester) async {
      await tester.pumpWidget(wrapStretch(const AppCard(
        margin: EdgeInsets.all(10),
        child: Text('카드'),
      )));
      // 800 전체 폭 중 좌우 margin 20 을 뺀 만큼이 카드 면이다.
      final face = tester.getSize(
        find.descendant(of: find.byType(AppCard), matching: find.byType(DecoratedBox)).first,
      );
      expect(face.width, 780);
    });
  });

  group('모양 / 탭', () {
    testWidgets('기본 radius 가 lg(18) 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      final br = decoOf(tester).borderRadius as BorderRadius;
      expect(br.topLeft.x, AppRadius.lg);
    });

    testWidgets('radius 를 넘기면 그 값을 쓴다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(radius: 6, child: Text('카드'))));
      final br = decoOf(tester).borderRadius as BorderRadius;
      expect(br.topLeft.x, 6);
    });

    testWidgets('기본 패딩이 16 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      final pad = tester.widget<Padding>(
        find.descendant(of: find.byType(AppCard), matching: find.byType(Padding)).first,
      );
      expect(pad.padding, const EdgeInsets.all(16));
    });

    testWidgets('onTap 이 있으면 AppTappable 을 경유한다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppCard(
        onTap: () => taps++,
        child: const Text('카드'),
      )));

      expect(find.byType(AppTappable), findsOneWidget);
      await tester.tap(find.text('카드'));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('onTap 이 없으면 AppTappable 을 만들지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      expect(find.byType(AppTappable), findsNothing);
    });

    testWidgets('InkWell 을 쓰지 않는다', (tester) async {
      await tester.pumpWidget(wrap(AppCard(onTap: () {}, child: const Text('카드'))));
      expect(find.byType(InkWell), findsNothing);
    });
  });
}
