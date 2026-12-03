import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/features/profile/data/profile_repository.dart';
import 'package:fishing_competition/features/profile/presentation/screens/profile_screen.dart';

/// 프로필이 못 떠도 **나갈 수는 있어야 한다.**
///
/// 로그아웃 버튼이 프로필 화면 상단 햄버거 메뉴 안에만 있었고, 그 메뉴는
/// 프로필이 떴을 때(`data:`)만 그려졌다. 그래서 프로필 조회가 실패하면
/// 로그아웃도 계정 전환도 할 수 없는 상태에 갇혔다.
///
/// 2026-12-03 실제로 갇혔다: `users` 행이 없는 계정으로 로그인되어 프로필이
/// "프로필을 불러오지 못했어요" 만 띄웠고, 폰의 앱 데이터를 지워서야
/// 빠져나올 수 있었다. 들어오는 문은 [blockReasonFor] 가 막고, 나가는 문은
/// 이 버튼이 맡는다.
void main() {
  testWidgets('프로필을 못 불러오면 로그아웃 버튼이 보인다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          myProfileProvider.overrideWith(
            (ref) => Future<UserProfile>.error(Exception('User not found')),
          ),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('프로필'), findsWidgets,
        reason: '왜 안 떴는지는 알려 줘야 한다');
    expect(find.text('로그아웃'), findsOneWidget,
        reason: '없으면 계정을 바꿀 방법이 없다 — 앱 데이터를 지워야 한다');
  });
}
