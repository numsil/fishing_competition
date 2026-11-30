import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fishing_competition/core/presentation/screens/main_screen.dart';
import 'package:fishing_competition/core/presentation/widgets/app_bottom_nav.dart';
import 'package:fishing_competition/core/presentation/widgets/live_league_bar.dart';
import 'package:fishing_competition/features/league/data/league_live_sync.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:fishing_competition/core/router/app_router.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';

/// MainScreen 을 셸로 쓰는 최소 라우터. 실제 화면 대신 플레이스홀더를 꽂아
/// 네비·PopScope 만 검증한다.
GoRouter _router(String initial) => GoRouter(
      initialLocation: initial,
      routes: [
        ShellRoute(
          builder: (_, __, child) => MainScreen(child: child),
          routes: [
            for (final p in [
              AppRoutes.feed,
              AppRoutes.league,
              AppRoutes.myLeague,
              AppRoutes.ranking,
              AppRoutes.profile,
            ])
              GoRoute(
                path: p,
                builder: (_, __) => Center(child: Text('화면 $p')),
              ),
          ],
        ),
      ],
    );

/// Supabase 를 건드리는 프로바이더(시작 신호 구독·내 리그)는 가짜로 바꾼다.
Future<void> pumpAt(WidgetTester tester, String path,
    {List<League> joined = const []}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      leagueLiveSyncProvider.overrideWith((ref) {}),
      myJoinedLeaguesProvider.overrideWith((ref) async => joined),
    ],
    child: MaterialApp.router(
      theme: AppTheme.darkTheme,
      routerConfig: _router(path),
    ),
  ));
  // pumpAndSettle 을 쓰지 않는다 — LIVE 바의 점이 끝없이 반복하는
  // 애니메이션이라 settle 이 영원히 끝나지 않는다. 이 테스트들이 보는 것은
  // 레이아웃뿐이므로 라우트 전환이 끝날 만큼만 돌린다.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  group('활성 탭 계산', () {
    testWidgets('경로마다 올바른 탭이 활성이다', (tester) async {
      for (final (path, expected) in [
        (AppRoutes.feed, 0),
        (AppRoutes.league, 1),
        (AppRoutes.ranking, 3),
        (AppRoutes.profile, 4),
      ]) {
        await pumpAt(tester, path);
        final nav = tester.widget<AppBottomNav>(find.byType(AppBottomNav));
        expect(nav.activeIndex, expected, reason: path);
      }
    });
  });

  group('안드로이드 뒤로가기', () {
    testWidgets('피드가 아니면 뒤로가기가 피드로 보낸다 — 앱이 닫히지 않는다',
        (tester) async {
      await pumpAt(tester, AppRoutes.ranking);
      expect(find.text('화면 ${AppRoutes.ranking}'), findsOneWidget);

      // 시스템 뒤로가기
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('화면 ${AppRoutes.feed}'), findsOneWidget);
    });

    testWidgets('피드에서 뒤로가기는 종료 다이얼로그를 띄운다', (tester) async {
      await pumpAt(tester, AppRoutes.feed);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('앱 종료'), findsOneWidget);
      expect(find.text('종료'), findsOneWidget);
    });
  });

  group('본문이 네비에 가려지지 않는다', () {
    testWidgets('본문 하단이 네비 예약 높이만큼 비어 있다', (tester) async {
      await pumpAt(tester, AppRoutes.feed);

      final screen = tester.getRect(find.byType(MainScreen));
      final navTop =
          tester.getRect(find.byKey(const Key('bottom-nav-bar-surface'))).top;
      final bodyBottom = tester.getRect(find.text('화면 ${AppRoutes.feed}')).bottom;

      expect(bodyBottom, lessThanOrEqualTo(navTop),
          reason: '본문이 네비바 아래로 내려갔다');
      expect(navTop, lessThan(screen.bottom));
    });
  });

  group('LIVE 바', () {
    final now = DateTime.now();
    League liveLeague() => League(
          id: 'L1',
          hostId: 'h',
          title: '11/28 백곡지 미니게임',
          location: 'x',
          startTime: now.subtract(const Duration(hours: 1)),
          endTime: now.add(const Duration(hours: 2)),
          status: 'in_progress',
          createdAt: now.subtract(const Duration(days: 1)),
        );

    testWidgets('진행중 리그가 없으면 바가 없다', (tester) async {
      await pumpAt(tester, AppRoutes.feed);
      expect(find.byType(LiveLeagueBar), findsNothing);
    });

    testWidgets('진행중 리그가 있으면 네비 위에 바가 뜨고 본문이 가려지지 않는다',
        (tester) async {
      await pumpAt(tester, AppRoutes.ranking, joined: [liveLeague()]);
      expect(find.text('11/28 백곡지 미니게임'), findsOneWidget);

      final bar = tester.getRect(find.byType(LiveLeagueBar));
      final navTop =
          tester.getRect(find.byKey(const Key('bottom-nav-bar-surface'))).top;
      final bodyBottom =
          tester.getRect(find.text('화면 ${AppRoutes.ranking}')).bottom;
      expect(bar.bottom, lessThanOrEqualTo(navTop));
      expect(bodyBottom, lessThanOrEqualTo(bar.top), reason: '본문이 바에 가렸다');
    });
  });
}
