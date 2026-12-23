import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/auth/data/auth_repository.dart';
import 'package:fishing_competition/features/feed/data/post_model.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_participant_detail_screen.dart';

/// 블라인드 리그가 진행중이면 내 조과도 피드에 공유하지 못한다 — 공유하면
/// 모두에게 보이니 가린 것이 풀린다. 서버도 막지만(posts_block_hidden_blind_share)
/// 메뉴에 두면 누르고 거절당한다.
const _leagueId = 'L1';
const _userId = 'U1';

final _me = User(
  id: _userId,
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: '2026-12-01T00:00:00Z',
);

const _entry = LeagueRankEntry(
  userId: _userId,
  username: '입질가즘',
  totalLength: 45,
  totalCount: 1,
  totalScore: 5,
  bestScore: 5,
  fishType: '배스',
  isLunker: false,
);

Future<void> _openMenu(WidgetTester tester, {required bool resultsHidden}) async {
  tester.view.physicalSize = const Size(1200, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      leagueUserPostsProvider(_leagueId, _userId).overrideWith((ref) async => [
            Post(
              id: 'p1',
              userId: _userId,
              leagueId: _leagueId,
              imageUrl: '',
              length: 45,
              createdAt: DateTime(2026, 12, 22, 9),
            ),
          ]),
      currentUserProvider.overrideWithValue(_me),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      home: LeagueParticipantDetailScreen(
        leagueId: _leagueId,
        userId: _userId,
        entry: _entry,
        rule: '최대어',
        catchLimit: 1,
        rank: 1,
        resultsHidden: resultsHidden,
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(LucideIcons.moreHorizontal));
  await tester.pumpAndSettle();
}

void main() {
  group('canShareCatchToFeed', () {
    test('내 조과이고 가린 동안이 아니면 공유할 수 있다', () {
      expect(canShareCatchToFeed(isMyPost: true, resultsHidden: false), isTrue);
    });

    test('가린 동안에는 내 조과도 공유하지 못한다', () {
      expect(canShareCatchToFeed(isMyPost: true, resultsHidden: true), isFalse);
    });

    test('남의 조과는 언제나 공유하지 못한다', () {
      expect(canShareCatchToFeed(isMyPost: false, resultsHidden: false), isFalse);
      expect(canShareCatchToFeed(isMyPost: false, resultsHidden: true), isFalse);
    });
  });

  testWidgets('블라인드 진행중: 메뉴에 피드에 공유가 없고 사진 저장은 있다', (tester) async {
    await _openMenu(tester, resultsHidden: true);

    expect(find.text('피드에 공유'), findsNothing);
    expect(find.text('사진 저장'), findsOneWidget);
  });

  testWidgets('평소에는 피드에 공유가 있다', (tester) async {
    await _openMenu(tester, resultsHidden: false);

    expect(find.text('피드에 공유'), findsOneWidget);
    expect(find.text('사진 저장'), findsOneWidget);
  });
}
