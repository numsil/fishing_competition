import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/auth/data/auth_repository.dart';
import 'package:fishing_competition/features/feed/data/post_model.dart';
import 'package:fishing_competition/features/league/data/league_end_time.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:fishing_competition/features/league/data/league_team_model.dart';
import 'package:fishing_competition/features/league/presentation/widgets/league_blind_tab.dart';
import 'package:fishing_competition/features/league/presentation/widgets/league_my_team_banner.dart';

/// 블라인드 리그가 진행중일 때 참가자에게 보이는 탭.
///
/// 시각은 화면이 지금 시각으로 판단하므로, 끝나는 시각을 먼 미래(진행중)나
/// 먼 과거(끝나는 시각 지남)로 두어 시험이 실행 시각에 흔들리지 않게 한다.
const _leagueId = 'L1';
const _userId = 'U1';

final _user = User(
  id: _userId,
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: '2026-12-01T00:00:00Z',
);

final _farEnd = DateTime(2099, 1, 2, 14);
final _farAutoEnd = DateTime(2099, 1, 2, 23, 59);

League _league({
  DateTime? end,
  DateTime? autoEnd,
  bool isTeamMode = false,
  String teamAssignMode = 'host',
  String rule = '최대어',
}) =>
    League(
      id: _leagueId,
      hostId: 'H1',
      title: '블라인드 대회',
      location: '백곡지',
      startTime: DateTime(2026, 12, 1, 6),
      endTime: end ?? _farEnd,
      status: 'in_progress',
      rule: rule,
      isBlind: true,
      isTeamMode: isTeamMode,
      teamAssignMode: teamAssignMode,
      autoEndAt: autoEnd ?? _farAutoEnd,
      createdAt: DateTime(2026, 11, 1),
    );

Post _post(String id, {double? length, double? weight, String review = 'approved'}) =>
    Post(
      id: id,
      userId: _userId,
      leagueId: _leagueId,
      imageUrl: '',
      length: length,
      weight: weight,
      reviewStatus: review,
      createdAt: DateTime(2026, 12, 22, 9),
    );

Future<void> _pump(
  WidgetTester tester, {
  required League league,
  List<Post> posts = const [],
  String? myStatus = 'approved',
  List<LeagueTeam> teams = const [],
  List<LeagueMember> members = const [],
}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUserProvider.overrideWith((ref) => _user),
      leagueUserPostsProvider(_leagueId, _userId)
          .overrideWith((ref) async => posts),
      myParticipantStatusProvider(_leagueId)
          .overrideWith((ref) async => myStatus),
      leagueTeamsProvider(_leagueId).overrideWith((ref) async => teams),
      leagueMembersProvider(_leagueId).overrideWith((ref) async => members),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(body: LeagueBlindTab(league: league)),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('안내 카드와 내 조과가 보이고, 보류는 보류라고 적힌다', (tester) async {
    final league = _league();
    await _pump(tester, league: league, posts: [
      _post('a', length: 45),
      _post('b', length: 30, review: 'held'),
    ]);

    expect(find.text('블라인드 리그예요'), findsOneWidget);
    expect(find.text(blindNoticeBody(league.autoEndAt, DateTime.now())),
        findsOneWidget);
    expect(find.text('내 조과'), findsOneWidget);
    expect(find.text('45cm'), findsOneWidget);
    expect(find.text('30cm'), findsOneWidget);
    expect(find.text('보류'), findsOneWidget);
  });

  testWidgets('올린 조과가 없으면 없다고 말한다', (tester) async {
    await _pump(tester, league: _league());

    expect(find.text('내 조과'), findsOneWidget);
    expect(find.text('아직 올린 조과가 없어요'), findsOneWidget);
  });

  testWidgets('참가자가 아니면 내 조과 칸이 없다', (tester) async {
    await _pump(tester, league: _league(), myStatus: null);

    expect(find.text('블라인드 리그예요'), findsOneWidget);
    expect(find.text('내 조과'), findsNothing);
    expect(find.text('아직 올린 조과가 없어요'), findsNothing);
  });

  testWidgets('무게 리그는 g 으로 적고, 거부된 조과는 거부라고 적힌다', (tester) async {
    await _pump(tester, league: _league(rule: '무게'), posts: [
      _post('a', length: 40, weight: 1200, review: 'rejected'),
    ]);

    expect(find.text('1200g'), findsOneWidget);
    expect(find.text('40cm'), findsNothing);
    expect(find.text('거부'), findsOneWidget);
  });

  group('내 팀 띠', () {
    const team = LeagueTeam(
      id: 'T1',
      leagueId: _leagueId,
      name: '붕어팀',
      sortOrder: 0,
      memberUserIds: [_userId],
    );

    testWidgets('팀을 직접 고르는 팀전의 승인 참가자에게 보인다', (tester) async {
      await _pump(
        tester,
        league: _league(isTeamMode: true, teamAssignMode: 'self'),
        teams: const [team],
      );

      expect(find.byType(LeagueMyTeamBanner), findsOneWidget);
      expect(find.text('내 팀: 붕어팀'), findsOneWidget);
    });

    testWidgets('끝나는 시각이 지나면 팀을 못 바꾸므로 띠가 없다', (tester) async {
      await _pump(
        tester,
        league: _league(
          isTeamMode: true,
          teamAssignMode: 'self',
          end: DateTime(2020, 1, 1, 14),
          autoEnd: DateTime(2020, 1, 1, 23, 59),
        ),
        teams: const [team],
      );

      expect(find.byType(LeagueMyTeamBanner), findsNothing);
    });

    testWidgets('개설자가 팀을 정하는 팀전에는 띠가 없다', (tester) async {
      await _pump(
        tester,
        league: _league(isTeamMode: true),
        teams: const [team],
      );

      expect(find.byType(LeagueMyTeamBanner), findsNothing);
    });
  });

  // 12/22 시험 뒤 결정: 대회에 안 나간 사람도 누가 나왔는지 궁금해한다.
  // 얼굴과 이름만 — 조과·점수·마릿수는 순위를 짐작하게 하므로 없다.
  group('참가자 목록', () {
    const members = [
      LeagueMember(userId: 'U2', username: '붕어왕'),
      LeagueMember(userId: _userId, username: '손맛좋아'),
      LeagueMember(userId: 'U3', username: '찌올림'),
    ];

    double top(WidgetTester t, String name) =>
        t.getTopLeft(find.text(name)).dy;

    testWidgets('참가자에게: 몇 명인지와 이름이 들어온 순서대로 보인다',
        (tester) async {
      await _pump(tester, league: _league(), members: members);
      await tester.scrollUntilVisible(find.text('찌올림'), 200);

      expect(find.text('참가자 3명'), findsOneWidget);
      expect(top(tester, '붕어왕'), lessThan(top(tester, '손맛좋아')));
      expect(top(tester, '손맛좋아'), lessThan(top(tester, '찌올림')));
    });

    testWidgets('참가 안 한 사람에게도 보인다', (tester) async {
      await _pump(tester, league: _league(), myStatus: null, members: members);
      await tester.scrollUntilVisible(find.text('찌올림'), 200);

      expect(find.text('내 조과'), findsNothing);
      expect(find.text('참가자 3명'), findsOneWidget);
      expect(find.text('붕어왕'), findsOneWidget);
    });

    testWidgets('아직 아무도 없으면 칸이 없다', (tester) async {
      await _pump(tester, league: _league(), myStatus: null);

      expect(find.textContaining(RegExp(r'^참가자 \d+명$')), findsNothing);
    });
  });
}
