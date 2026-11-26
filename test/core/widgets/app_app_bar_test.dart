import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_app_bar.dart';
import 'package:fishing_competition/core/widgets/app_icon_button.dart';

Widget wrap(Widget appBar, {Widget? body}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        appBar: appBar as PreferredSizeWidget,
        body: body ?? const SizedBox(),
      ),
    );

/// 라우트를 하나 더 쌓아 canPop 이 true 인 상태를 만든다.
Widget wrapPushed(Widget appBar) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Builder(
        builder: (context) => Scaffold(
          body: Builder(
            builder: (inner) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                Navigator.of(inner).push(MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: appBar as PreferredSizeWidget,
                    body: const SizedBox(),
                  ),
                ));
              });
              return const SizedBox();
            },
          ),
        ),
      ),
    );

AppIconButton action(String key, IconData icon, String label) =>
    AppIconButton(
      key: Key(key),
      icon: icon,
      semanticLabel: label,
      onTap: () {},
    );

void main() {
  group('타이틀', () {
    testWidgets('title 이 h2 스타일로 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '리그 관리')));

      final t = tester.widget<Text>(find.text('리그 관리'));
      expect(t.style?.fontSize, AppTextStyles.h2.fontSize);
      expect(t.style?.fontWeight, AppTextStyles.h2.fontWeight);
      expect(t.style?.color, AppColors.textPrimary);
    });

    testWidgets('렌더된 타이틀에 Pretendard 가 적용된다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '리그 관리')));

      final rich = tester.widget<RichText>(find.descendant(
        of: find.byType(AppAppBar),
        matching: find.byType(RichText),
      ));
      expect(rich.text.style?.fontFamily, contains(AppTextStyles.fontFamily));
    });

    testWidgets('왼쪽 정렬이다 — centerTitle false', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '리그 관리')));

      final screenWidth = tester.getSize(find.byType(Scaffold)).width;
      expect(tester.getCenter(find.text('리그 관리')).dx,
          lessThan(screenWidth / 2));
    });

    testWidgets('titleWidget 이 title 을 이긴다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(
        title: '리그 관리',
        titleWidget: Text('커스텀', key: Key('custom-title')),
      )));

      expect(find.byKey(const Key('custom-title')), findsOneWidget);
      expect(find.text('리그 관리'), findsNothing);
    });

    testWidgets('둘 다 없으면 타이틀 없이 그려진다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar()));
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
            of: find.byType(AppAppBar), matching: find.byType(Text)),
        findsNothing,
      );
    });

    testWidgets('긴 타이틀이 한 줄 ellipsis 된다', (tester) async {
      const long = '가을 감성돔 리그 참가자 조과 검수 및 순위 확정 관리';
      await tester.pumpWidget(wrap(const AppAppBar(title: long)));

      expect(tester.takeException(), isNull);
      final t = tester.widget<Text>(find.text(long));
      expect(t.maxLines, 1);
      expect(t.overflow, TextOverflow.ellipsis);
      // 실제로 한 줄 높이를 넘지 않는다.
      expect(tester.getSize(find.text(long)).height,
          lessThanOrEqualTo(AppAppBar.toolbarHeight));
    });
  });

  group('높이 / 모양', () {
    test('toolbarHeight 가 52 다', () {
      expect(AppAppBar.toolbarHeight, 52.0);
    });

    testWidgets('preferredSize 가 toolbarHeight 다', (tester) async {
      const bar = AppAppBar(title: '리그');
      expect(bar.preferredSize.height, AppAppBar.toolbarHeight);
    });

    testWidgets('bottom 이 있으면 preferredSize 에 더해진다', (tester) async {
      const bar = AppAppBar(
        title: '리그',
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(48),
          child: SizedBox(),
        ),
      );
      expect(bar.preferredSize.height, AppAppBar.toolbarHeight + 48);
    });

    testWidgets('TabBar bottom 이 실제로 잘리지 않는다', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        home: DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: const AppAppBar(
              title: '리그',
              bottom: TabBar(tabs: [Tab(text: 'A'), Tab(text: 'B')]),
            ),
            body: const SizedBox(),
          ),
        ),
      ));

      final barHeight = tester.getSize(find.byType(AppBar)).height;
      final tabHeight = tester.getSize(find.byType(TabBar)).height;
      expect(barHeight, AppAppBar.toolbarHeight + tabHeight);
      expect(
        tester.getBottomLeft(find.byType(TabBar)).dy,
        lessThanOrEqualTo(tester.getBottomLeft(find.byType(AppBar)).dy),
      );
    });

    testWidgets('배경이 bg 이고 elevation 이 0 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '리그')));

      final bar = tester.widget<AppBar>(find.byType(AppBar));
      expect(bar.backgroundColor, AppColors.bg);
      expect(bar.elevation, 0);
      expect(bar.scrolledUnderElevation, 0);
    });

    testWidgets('스크롤해도 바 색이 변하지 않는다', (tester) async {
      await tester.pumpWidget(wrap(
        const AppAppBar(title: '리그'),
        body: ListView(
          children: List.generate(
              40, (i) => SizedBox(height: 60, child: Text('row $i'))),
        ),
      ));

      Color? barColor() {
        final material = tester.widget<Material>(find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(Material),
        ).first);
        return material.color;
      }

      final before = barColor();
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(barColor(), before);
      expect(barColor(), AppColors.bg);
    });

    test('bottom 이 있으면 preferredSize 가 52 + bottom 높이다', () {
      const tabs = TabBar(tabs: [Tab(text: 'A'), Tab(text: 'B')]);
      const bar = AppAppBar(title: '랭킹', bottom: tabs);

      expect(bar.preferredSize.height,
          AppAppBar.toolbarHeight + tabs.preferredSize.height);
    });

    testWidgets('bottom 의 TabBar 가 실제로 그려지고 본문과 겹치지 않는다',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        home: const DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppAppBar(
              title: '랭킹',
              bottom: TabBar(tabs: [Tab(text: '전체'), Tab(text: '진행')]),
            ),
            body: Center(child: Text('본문')),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('전체'), findsOneWidget);
      expect(find.text('진행'), findsOneWidget);

      final tabBottom = tester.getRect(find.byType(TabBar)).bottom;
      final bodyTop = tester.getRect(find.text('본문')).top;
      expect(bodyTop, greaterThanOrEqualTo(tabBottom),
          reason: '본문이 TabBar 아래로 들어갔다');
    });

    testWidgets('bottom 이 없으면 전체 높이가 정확히 52 다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '피드')));
      await tester.pumpAndSettle();

      final h = tester.getSize(find.byType(AppBar)).height;
      expect(h, AppAppBar.toolbarHeight);
    });
  });

  group('뒤로가기', () {
    testWidgets('pop 할 수 없으면 뒤로가기를 그리지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '피드')));
      expect(find.byKey(const Key('app-app-bar-back')), findsNothing);
    });

    testWidgets('pop 할 수 있으면 뒤로가기가 나온다', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(title: '상세')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-app-bar-back')), findsOneWidget);
    });

    testWidgets('showBack false 면 그리지 않는다', (tester) async {
      await tester.pumpWidget(
          wrapPushed(const AppAppBar(title: '상세', showBack: false)));
      await tester.pumpAndSettle();
      // 같은 구성에서 showBack 만 true 일 때 나온다는 건 위 테스트가 증명한다.
      expect(find.text('상세'), findsOneWidget);
      expect(find.byKey(const Key('app-app-bar-back')), findsNothing);
    });

    testWidgets('AppIconButton 을 쓴다 — IconButton 이 아니다', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(title: '상세')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
            of: find.byType(AppAppBar), matching: find.byType(AppIconButton)),
        findsOneWidget,
      );
      expect(find.byType(IconButton), findsNothing);
      expect(find.byType(BackButton), findsNothing);
    });

    testWidgets('onBack 을 주면 그것이 호출된다', (tester) async {
      var backs = 0;
      await tester.pumpWidget(wrapPushed(AppAppBar(
        title: '상세',
        onBack: () => backs++,
      )));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('app-app-bar-back')));
      await tester.pumpAndSettle();
      expect(backs, 1);
      // onBack 이 기본 pop 을 대체했다.
      expect(find.text('상세'), findsOneWidget);
    });

    testWidgets('onBack 이 없으면 화면을 pop 한다', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(title: '상세')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('app-app-bar-back')));
      await tester.pumpAndSettle();
      expect(find.text('상세'), findsNothing);
    });

    testWidgets('뒤로가기에 접근성 라벨이 있다', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(title: '상세')));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('뒤로'), findsOneWidget);
    });

    testWidgets('leadingIcon 을 넘기면 그 아이콘을 그린다 — 닫기 흐름용', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(
        title: '조과 등록',
        leadingIcon: LucideIcons.x,
        leadingSemanticLabel: '닫기',
      )));
      await tester.pumpAndSettle();

      final btn = tester.widget<AppIconButton>(
        find.byKey(const Key('app-app-bar-back')),
      );
      expect(btn.icon, LucideIcons.x);
      expect(btn.semanticLabel, '닫기');
    });

    testWidgets('leadingIcon 기본값은 chevronLeft 이고 라벨은 뒤로 다', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(title: '상세')));
      await tester.pumpAndSettle();

      final btn = tester.widget<AppIconButton>(
        find.byKey(const Key('app-app-bar-back')),
      );
      expect(btn.icon, LucideIcons.chevronLeft);
      expect(btn.semanticLabel, '뒤로');
    });

    testWidgets('leadingIcon 을 줘도 showBack false 면 그리지 않는다', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(
        title: '조과 등록',
        leadingIcon: LucideIcons.x,
        showBack: false,
      )));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-app-bar-back')), findsNothing);
    });

    testWidgets('onBack 을 주면 기본 maybePop 대신 그걸 부른다 — 닫기 2곳이 의존', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(wrapPushed(AppAppBar(
        title: '조과 등록',
        leadingIcon: LucideIcons.x,
        onBack: () => tapped++,
      )));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('app-app-bar-back')));
      await tester.pumpAndSettle();
      expect(tapped, 1);
      // 콜백이 pop 을 대신했으므로 화면이 그대로 남아 있다.
      expect(find.text('조과 등록'), findsOneWidget);
    });

    testWidgets('pop 할 수 없어도 onBack 이 있으면 뒤로가기를 그린다 — go() 로 진입한 화면',
        (tester) async {
      var tapped = 0;
      await tester.pumpWidget(wrap(AppAppBar(
        title: '회원가입',
        onBack: () => tapped++,
      )));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app-app-bar-back')), findsOneWidget);
      await tester.tap(find.byKey(const Key('app-app-bar-back')));
      await tester.pumpAndSettle();
      expect(tapped, 1);
    });

    testWidgets('pop 할 수 없고 onBack 도 없으면 그리지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '피드')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-app-bar-back')), findsNothing);
    });

    testWidgets('showBack false 는 onBack 이 있어도 막는다 — 절대적 차단', (tester) async {
      await tester.pumpWidget(wrap(AppAppBar(
        title: '회원가입',
        showBack: false,
        onBack: () {},
      )));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-app-bar-back')), findsNothing);
    });

    testWidgets('leadingEnabled false 면 버튼은 보이되 눌리지 않는다', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(wrapPushed(AppAppBar(
        title: '피드에 공유',
        leadingEnabled: false,
        onBack: () => tapped++,
      )));
      await tester.pumpAndSettle();

      // 자리를 지킨다 — 사라지면 titleSpacing 이 바뀌어 타이틀이 점프한다.
      expect(find.byKey(const Key('app-app-bar-back')), findsOneWidget);

      final btn = tester.widget<AppIconButton>(
        find.byKey(const Key('app-app-bar-back')),
      );
      expect(btn.onTap, isNull, reason: '비활성이면 콜백이 등록되지 않는다');

      await tester.tap(find.byKey(const Key('app-app-bar-back')));
      await tester.pumpAndSettle();
      expect(tapped, 0);
    });

    testWidgets('leadingEnabled 기본값은 true 다', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(wrapPushed(AppAppBar(
        title: '상세',
        onBack: () => tapped++,
      )));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('app-app-bar-back')));
      await tester.pumpAndSettle();
      expect(tapped, 1);
    });

    testWidgets('leadingEnabled false + onBack 없음 — 버튼은 남고 눌리지 않는다',
        (tester) async {
      // album_bundle_share_screen 이 쓰는 형태다. onBack 없이 비활성만 거는 경우
      // 버튼이 사라지면 titleSpacing 이 바뀌어 타이틀이 점프한다.
      await tester.pumpWidget(wrapPushed(const AppAppBar(
        title: '피드에 공유',
        leadingEnabled: false,
      )));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app-app-bar-back')), findsOneWidget);
      final btn = tester.widget<AppIconButton>(
        find.byKey(const Key('app-app-bar-back')),
      );
      expect(btn.onTap, isNull);
    });
  });

  group('액션', () {
    testWidgets('actions 가 우측에 순서대로 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppAppBar(
        title: '피드',
        actions: [
          action('a1', LucideIcons.search, '검색'),
          action('a2', LucideIcons.plus, '추가'),
        ],
      )));

      expect(tester.getCenter(find.byKey(const Key('a1'))).dx,
          lessThan(tester.getCenter(find.byKey(const Key('a2'))).dx));
      expect(tester.getCenter(find.byKey(const Key('a1'))).dx,
          greaterThan(tester.getCenter(find.text('피드')).dx));
    });

    testWidgets('actions 가 비면 빈 영역이 없다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '피드')));
      expect(
        find.descendant(
            of: find.byType(AppAppBar), matching: find.byType(AppIconButton)),
        findsNothing,
      );
    });

    testWidgets('액션 우측 여백이 통일돼 있다', (tester) async {
      await tester.pumpWidget(wrap(AppAppBar(
        title: '피드',
        actions: [action('a1', LucideIcons.plus, '추가')],
      )));

      final screenWidth = tester.getSize(find.byType(Scaffold)).width;
      final right = tester.getTopRight(find.byKey(const Key('a1'))).dx;
      expect(screenWidth - right, greaterThanOrEqualTo(8.0));
      expect(screenWidth - right, lessThanOrEqualTo(16.0));
    });

    testWidgets('긴 타이틀 + 뒤로가기 + 액션 여러 개여도 넘치지 않는다', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const long = '가을 감성돔 리그 참가자 조과 검수 및 순위 확정 관리 화면';
      await tester.pumpWidget(wrapPushed(AppAppBar(
        title: long,
        actions: [
          action('a1', LucideIcons.search, '검색'),
          action('a2', LucideIcons.plus, '추가'),
          action('a3', LucideIcons.settings, '설정'),
        ],
      )));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // 액션이 화면 안에 남아 있다.
      expect(tester.getTopRight(find.byKey(const Key('a3'))).dx,
          lessThanOrEqualTo(360.0));
      // 타이틀이 뒤로가기와 첫 액션 사이에 끼어 있다.
      expect(tester.getTopRight(find.text(long)).dx,
          lessThanOrEqualTo(tester.getTopLeft(find.byKey(const Key('a1'))).dx));
      expect(tester.getTopLeft(find.text(long)).dx,
          greaterThanOrEqualTo(
              tester.getTopRight(find.byKey(const Key('app-app-bar-back'))).dx));
    });
  });
}
