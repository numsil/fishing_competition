import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/follow/data/follow_repository.dart';
import 'package:fishing_competition/features/league/data/league_invite_repository.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_invite_screen.dart';

/// 리그 초대 화면의 추천 목록은 **검색칸을 탭하는 순간** 떠야 한다.
///
/// 예전에는 '빈 칸으로 검색 버튼을 눌러야' 팔로잉이 나왔다. 피드는 탭하면
/// 바로 떴으므로 사용자는 여기서도 탭했고, 아무 일도 일어나지 않았다.
/// 그래서 '팔로잉 목록이 안 뜬다' 로 보였다. 이 테스트가 그 회귀를 막는다.
const _leagueId = 'L1';

FollowUser _u(String name, String key) => FollowUser(
      userId: 'id-$key',
      username: name,
      userKey: key,
      isLunkerClub: false,
      isFollowing: true,
      followedAt: DateTime(2026, 11, 1),
    );

Future<void> _pump(
  WidgetTester tester, {
  required List<FollowUser> followings,
}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      myFollowingsForFeedProvider.overrideWith((ref) async => followings),
      // 보낸 초대는 이 테스트의 관심사가 아니다. Supabase 를 타지 않게 비운다.
      sentLeagueInvitesProvider(_leagueId)
          .overrideWith((ref) async => const <LeagueInvite>[]),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      home: const LeagueInviteScreen(
        leagueId: _leagueId,
        leagueTitle: '테스트 리그',
        inviterUsername: '빌런',
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('검색칸을 탭하면 팔로잉이 뜬다', () {
    testWidgets('탭 전에는 목록이 없다', (tester) async {
      await _pump(tester, followings: [_u('입질가즘', 'bite')]);

      expect(find.text('팔로잉'), findsNothing);
      expect(find.text('입질가즘'), findsNothing);
    });

    testWidgets('탭하면 팔로잉 목록이 오버레이로 뜬다', (tester) async {
      await _pump(tester, followings: [
        _u('입질가즘', 'bite'),
        _u('바르칸', 'barkan'),
      ]);

      await tester.tap(find.byType(TextFormField));
      await tester.pumpAndSettle();

      expect(find.text('팔로잉'), findsOneWidget);
      expect(find.text('입질가즘'), findsOneWidget);
      expect(find.text('@bite'), findsOneWidget);
      expect(find.text('바르칸'), findsOneWidget);
    });

    testWidgets('팔로우한 사람이 없으면 이유를 말해 준다', (tester) async {
      await _pump(tester, followings: const []);

      await tester.tap(find.byType(TextFormField));
      await tester.pumpAndSettle();

      expect(find.textContaining('아직 팔로우한 사람이 없어요'), findsOneWidget);
    });
  });

  group('예전 조작 방식은 사라졌다', () {
    testWidgets('검색 버튼이 없다 — 칸 자체가 검색이다', (tester) async {
      await _pump(tester, followings: [_u('입질가즘', 'bite')]);

      expect(find.widgetWithText(ElevatedButton, '검색'), findsNothing);
      expect(find.text('검색'), findsNothing);
    });
  });
}
