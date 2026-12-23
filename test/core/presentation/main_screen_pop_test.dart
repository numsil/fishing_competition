import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fishing_competition/core/presentation/screens/main_screen.dart';
import 'package:fishing_competition/core/presentation/widgets/app_bottom_nav.dart';
import 'package:fishing_competition/core/presentation/widgets/live_league_bar.dart';
import 'package:fishing_competition/features/auth/data/auth_repository.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_uploader.dart';
import 'package:fishing_competition/features/catch_box/data/league_end_reminder.dart';
import 'package:fishing_competition/features/league/data/league_live_sync.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:fishing_competition/core/router/app_router.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';

/// 업로드를 하지 않는 업로더. MainScreen 이 결과를 구독만 한다.
class _NoUploader extends Fake implements CatchBoxUploader {
  @override
  Stream<UploadRunResult> get results => const Stream.empty();
}

class _NoReminders extends Fake implements LeagueEndReminderScheduler {
  @override
  Future<void> sync(List<LeagueReminder> reminders) async {}
}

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

/// Supabase 를 건드리는 프로바이더(시작 신호 구독·내 리그·로그인·보관함·
/// 알림)는 가짜로 바꾼다. 로그인하지 않은 상태라 업로드는 돌지 않는다.
Future<void> pumpAt(WidgetTester tester, String path,
    {List<League> joined = const []}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      leagueLiveSyncProvider.overrideWith((ref) {}),
      myJoinedLeaguesProvider.overrideWith((ref) async => joined),
      currentUserProvider.overrideWith((ref) => null),
      catchBoxUploaderProvider.overrideWithValue(_NoUploader()),
      catchBoxItemsProvider
          .overrideWith((ref) => Stream.value(const <CatchBoxItem>[])),
      leagueEndReminderSchedulerProvider.overrideWithValue(_NoReminders()),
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

/// MainScreen 이 건 PopScope 의 canPop. 제네릭 인자가 추론으로 정해져서
/// `find.byType(PopScope)` 로는 잡히지 않으므로 술어로 찾는다.
bool _canPopOf(WidgetTester tester) {
  final w = tester.widgetList(find.byWidgetPredicate((w) => w is PopScope)).first
      as dynamic;
  return w.canPop as bool;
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

    testWidgets('피드에서 뒤로가기는 가로채지 않는다 — 그냥 나간다', (tester) async {
      // 안드로이드에서 최상단의 뒤로가기는 '앱을 떠난다' 가 기본 계약이다.
      // 종료 확인 팝업은 지키는 것이 없다 — 안드로이드는 앱을 메모리에
      // 남겨 두므로 다시 열면 보던 화면 그대로다. 게다가 targetSdk 36 은
      // 예측형 뒤로가기라, 홈이 미리 보이며 밀려나던 화면이 팝업 때문에
      // 다시 튕겨 들어와 고장난 것처럼 보인다.
      await pumpAt(tester, AppRoutes.feed);

      // PopScope 는 제네릭이라 byType 으로 타입을 맞추기 번거롭다.
      expect(_canPopOf(tester), isTrue, reason: '시스템이 처리하게 둔다');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('앱 종료'), findsNothing);
    });

    testWidgets('피드가 아닌 탭에서는 여전히 가로챈다', (tester) async {
      // 탭 사이 이동은 가로채야 한다. 안 그러면 랭킹 탭에서 뒤로가기를
      // 눌렀을 때 피드로 가지 않고 앱이 꺼진다.
      await pumpAt(tester, AppRoutes.ranking);
      expect(_canPopOf(tester), isFalse);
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
