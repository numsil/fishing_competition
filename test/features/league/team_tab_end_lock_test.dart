import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/auth/data/auth_repository.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:fishing_competition/features/league/data/league_team_model.dart';
import 'package:fishing_competition/features/league/presentation/widgets/league_my_team_banner.dart';
import 'package:fishing_competition/features/league/presentation/widgets/league_team_ranking_tab.dart';

/// 팀 순위 탭의 '내 팀' 띠는 끝나는 시각부터 사라진다.
///
/// 서버는 끝나는 시각부터 팀 바꾸기를 막는다(lock_team_after_end). 자동 종료
/// 전이라 상태가 아직 진행중이어도 띠의 '변경' 을 두면 누르고 거절당한다.
const _leagueId = 'L1';
const _userId = 'U1';

final _me = User(
  id: _userId,
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: '2026-12-01T00:00:00Z',
);

League _league({required DateTime end}) => League(
      id: _leagueId,
      hostId: 'H1',
      title: '팀 대회',
      location: '백곡지',
      startTime: DateTime(2026, 12, 1, 6),
      endTime: end,
      status: 'in_progress',
      isTeamMode: true,
      teamAssignMode: 'self',
      createdAt: DateTime(2026, 11, 1),
    );

Future<void> _pump(WidgetTester tester, League league) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUserProvider.overrideWithValue(_me),
      myParticipantStatusProvider(_leagueId)
          .overrideWith((ref) async => 'approved'),
      leagueTeamsProvider(_leagueId).overrideWith((ref) async => const [
            LeagueTeam(
              id: 'T1',
              leagueId: _leagueId,
              name: '붕어팀',
              sortOrder: 0,
              memberUserIds: [_userId],
            ),
          ]),
      leagueRankingProvider(_leagueId).overrideWith((ref) async => const [
            LeagueRankEntry(
              userId: _userId,
              username: '입질가즘',
              totalLength: 45,
              totalCount: 1,
              totalScore: 5,
              bestScore: 5,
              fishType: '배스',
              isLunker: false,
            ),
          ]),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: LeagueTeamRankingTab(
          league: league,
          isDark: true,
          accent: AppColors.accent,
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('끝나는 시각 전에는 내 팀 띠가 있다', (tester) async {
    await _pump(tester, _league(end: DateTime(2099, 1, 2, 14)));

    expect(find.byType(LeagueMyTeamBanner), findsOneWidget);
  });

  testWidgets('끝나는 시각이 지나면 진행중이어도 띠가 없다', (tester) async {
    await _pump(tester, _league(end: DateTime(2020, 1, 1, 14)));

    expect(find.byType(LeagueMyTeamBanner), findsNothing);
  });
}
