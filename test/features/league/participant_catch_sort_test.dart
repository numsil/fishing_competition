import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/auth/data/auth_repository.dart';
import 'package:fishing_competition/features/feed/data/post_model.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_participant_detail_screen.dart';

/// 참가자 조과 목록의 정렬 버튼.
///
/// 줄 세우는 규칙 자체는 `catch_sort_test.dart` 가 본다. 여기서는 버튼이
/// 화면에 붙어 있고, 누르면 카드 순서가 실제로 바뀌는지만 본다.
const _leagueId = 'L1';
const _userId = 'U1';

final _t0 = DateTime(2026, 12, 16, 9);

Post _post({
  required String id,
  required String caption,
  double? length,
  double? weight,
  required int hoursAgo,
}) =>
    Post(
      id: id,
      userId: _userId,
      leagueId: _leagueId,
      imageUrl: '',
      caption: caption,
      length: length,
      weight: weight,
      createdAt: _t0.subtract(Duration(hours: hoursAgo)),
    );

const _entry = LeagueRankEntry(
  userId: _userId,
  username: '입질가즘',
  totalLength: 100,
  totalCount: 3,
  totalScore: 10,
  bestScore: 5,
  fishType: '배스',
  isLunker: false,
);

Future<void> _pump(
  WidgetTester tester, {
  required List<Post> posts,
  String rule = '최대어',
}) async {
  // 조과 카드는 목록이 게을러서 화면에 들어온 것만 그린다. 두 장을 한꺼번에
  // 보려면 화면이 충분히 길어야 한다.
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      leagueUserPostsProvider(_leagueId, _userId)
          .overrideWith((ref) async => posts),
      // 내 조과가 아니어야 더보기 메뉴가 안 붙어 목록이 단순해진다.
      currentUserProvider.overrideWithValue(null),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      // 순위 탭에서 눌러 들어가는 구조를 그대로 흉내 낸다 — '나갔다 들어오기'
      // 를 보려면 뒤로가기가 있는 진짜 화면 더미가 필요하다.
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => LeagueParticipantDetailScreen(
                    leagueId: _leagueId,
                    userId: _userId,
                    entry: _entry,
                    rule: rule,
                    catchLimit: 1,
                    rank: 1,
                  ),
                ),
              ),
              child: const Text('조과 보기'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('조과 보기'));
  await tester.pumpAndSettle();
}

/// 화면에 그려진 메모 글을 위에서 아래 순서로 읽는다.
List<String> _cardOrder(WidgetTester tester, List<String> captions) {
  final seen = <(double, String)>[];
  for (final c in captions) {
    final found = find.text(c);
    if (found.evaluate().isEmpty) continue;
    seen.add((tester.getTopLeft(found.first).dy, c));
  }
  seen.sort((a, b) => a.$1.compareTo(b.$1));
  return seen.map((e) => e.$2).toList();
}

void main() {
  group('정렬 버튼', () {
    testWidgets('처음에는 잡은 순서다', (tester) async {
      await _pump(tester, posts: [
        _post(id: 'a', caption: '작은놈', length: 32, hoursAgo: 0),
        _post(id: 'b', caption: '큰놈', length: 58, hoursAgo: 2),
      ]);

      expect(find.text('잡은 순서'), findsOneWidget);
      expect(_cardOrder(tester, ['작은놈', '큰놈']), ['작은놈', '큰놈'],
          reason: '서버가 준 최신순 그대로여야 한다');
    });

    testWidgets('누르면 큰 순서로 바뀌고 카드가 실제로 뒤집힌다', (tester) async {
      await _pump(tester, posts: [
        _post(id: 'a', caption: '작은놈', length: 32, hoursAgo: 0),
        _post(id: 'b', caption: '큰놈', length: 58, hoursAgo: 2),
      ]);

      await tester.tap(find.text('잡은 순서'));
      await tester.pumpAndSettle();

      expect(find.text('큰 순서'), findsOneWidget);
      expect(find.text('잡은 순서'), findsNothing);
      expect(_cardOrder(tester, ['작은놈', '큰놈']), ['큰놈', '작은놈']);
    });

    testWidgets('다시 누르면 잡은 순서로 돌아온다', (tester) async {
      await _pump(tester, posts: [
        _post(id: 'a', caption: '작은놈', length: 32, hoursAgo: 0),
        _post(id: 'b', caption: '큰놈', length: 58, hoursAgo: 2),
      ]);

      await tester.tap(find.text('잡은 순서'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('큰 순서'));
      await tester.pumpAndSettle();

      expect(find.text('잡은 순서'), findsOneWidget);
      expect(_cardOrder(tester, ['작은놈', '큰놈']), ['작은놈', '큰놈']);
    });

    testWidgets('무게 리그에서는 무거운 순서라고 적는다', (tester) async {
      // 글자가 '큰 순서' 로 같으면 무엇으로 줄 세웠는지 알 수 없다.
      await _pump(
        tester,
        rule: '무게',
        posts: [
          _post(id: 'a', caption: '가벼움', weight: 500, hoursAgo: 0),
          _post(id: 'b', caption: '무거움', weight: 3000, hoursAgo: 2),
        ],
      );

      await tester.tap(find.text('잡은 순서'));
      await tester.pumpAndSettle();

      expect(find.text('무거운 순서'), findsOneWidget);
      expect(_cardOrder(tester, ['가벼움', '무거움']), ['무거움', '가벼움']);
    });

    testWidgets('화면을 나갔다 들어와도 고른 순서를 기억한다', (tester) async {
      // 한 번 큰 순서로 보기 시작하면 계속 그렇게 보고 싶다. 참가자를
      // 옮겨 다닐 때마다 잡은 순서로 되돌아가면 매번 다시 눌러야 한다.
      await _pump(tester, posts: [
        _post(id: 'a', caption: '작은놈', length: 32, hoursAgo: 0),
        _post(id: 'b', caption: '큰놈', length: 58, hoursAgo: 2),
      ]);

      await tester.tap(find.text('잡은 순서'));
      await tester.pumpAndSettle();
      expect(find.text('큰 순서'), findsOneWidget);

      // 뒤로 나갔다가 다시 들어온다. 앱바의 뒤로가기는 공용 위젯이라
      // 툴팁이 없어, 네비게이터를 직접 되돌린다.
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('조과 보기'));
      await tester.pumpAndSettle();

      expect(find.text('큰 순서'), findsOneWidget,
          reason: '다시 들어와도 큰 순서여야 한다');
      expect(_cardOrder(tester, ['작은놈', '큰놈']), ['큰놈', '작은놈']);
    });

    testWidgets('조과가 하나면 버튼이 없다', (tester) async {
      await _pump(tester, posts: [
        _post(id: 'a', caption: '한마리', length: 40, hoursAgo: 0),
      ]);

      expect(find.text('잡은 순서'), findsNothing);
    });

    testWidgets('조과가 없으면 버튼이 없다', (tester) async {
      await _pump(tester, posts: const []);

      expect(find.text('잡은 순서'), findsNothing);
      expect(find.text('등록된 조과가 없습니다'), findsOneWidget);
    });
  });
}
