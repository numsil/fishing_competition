import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:fishing_competition/features/league/presentation/widgets/league_mode_badge.dart';

/// 2026-12-22 시험 뒤 결정: 리그 카드만 보고도 블라인드 대회인지 알 수 있어야
/// 한다 — 들어가 봐야 아는 건 늦다(참가를 정하기 전에 알아야 한다).
///
/// 모집중·진행중에만 붙인다. 끝난 리그는 이미 결과가 공개돼 가릴 게 없다.
League _league({bool isBlind = true, String status = 'in_progress'}) => League(
      id: 'L1',
      hostId: 'h',
      title: '테스트',
      location: '백곡지',
      startTime: DateTime(2026, 12, 22, 10),
      endTime: DateTime(2026, 12, 22, 14),
      status: status,
      isBlind: isBlind,
      createdAt: DateTime(2026, 12, 1),
    );

void main() {
  testWidgets('블라인드 배지는 눈 감은 아이콘과 글자로 보인다', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: const Scaffold(body: Center(child: LeagueBlindBadge())),
    ));
    expect(find.text('블라인드'), findsOneWidget);
    expect(find.byIcon(LucideIcons.eyeOff), findsOneWidget);
  });

  group('showsBlindBadge — 카드에 붙이는가', () {
    test('블라인드 리그: 모집중·진행중이면 붙인다', () {
      expect(showsBlindBadge(_league(status: 'recruiting')), isTrue);
      expect(showsBlindBadge(_league(status: 'in_progress')), isTrue);
    });

    test('블라인드 리그라도 끝났거나 취소됐으면 안 붙인다', () {
      expect(showsBlindBadge(_league(status: 'completed')), isFalse);
      expect(showsBlindBadge(_league(status: 'canceled')), isFalse);
    });

    test('블라인드가 아니면 언제든 안 붙인다', () {
      for (final s in ['recruiting', 'in_progress', 'completed']) {
        expect(showsBlindBadge(_league(isBlind: false, status: s)), isFalse,
            reason: s);
      }
    });
  });

  // 카드 세 곳(리그 목록, 나의 리그 진행중 카드, 나의 리그 목록 카드)이
  // 모두 같은 규칙으로 붙이는지 — 한 곳만 빠져도 화면마다 말이 달라진다.
  test('리그 카드 세 곳이 모두 같은 규칙으로 배지를 붙인다', () {
    final list = File(
            'lib/features/league/presentation/screens/league_screen.dart')
        .readAsStringSync();
    final mine = File(
            'lib/features/my_league/presentation/screens/my_league_screen.dart')
        .readAsStringSync();
    expect('showsBlindBadge('.allMatches(list).length, 1,
        reason: '리그 목록 카드');
    expect('showsBlindBadge('.allMatches(mine).length, 2,
        reason: '나의 리그 카드 두 곳');
    expect('LeagueBlindBadge()'.allMatches(list).length, 1);
    expect('LeagueBlindBadge()'.allMatches(mine).length, 2);
  });
}
