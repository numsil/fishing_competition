import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/features/inquiry/data/inquiry_repository.dart';
import 'package:fishing_competition/features/inquiry/presentation/screens/inquiry_list_screen.dart';

/// 문의함은 운영자가 **문의를 놓치지 않기 위한** 화면이다. 그래서 세 가지
/// 상태가 전부 말이 되어야 한다 — 쌓인 것, 빈 것, 못 불러온 것.
///
/// 특히 실패 상태에 "다시 시도" 가 있어야 한다. 없으면 앱을 껐다 켜는 것
/// 말고는 길이 없다 — 프로필 화면에서 실제로 그랬다.
void main() {
  Widget host(List<Override> overrides) => ProviderScope(
        overrides: overrides,
        child: const MaterialApp(home: InquiryListScreen()),
      );

  InquiryThread thread({int unread = 0}) => InquiryThread(
        conversationId: 'c1',
        userId: 'u1',
        username: '입질가즘',
        lastMessage: '비공개 리그 질문이요',
        lastMessageAt: DateTime(2026, 12, 3),
        unreadCount: unread,
      );

  testWidgets('문의가 쌓이면 보낸 사람과 내용이 보인다', (tester) async {
    await tester.pumpWidget(host([
      inquiryThreadsProvider.overrideWith((ref) async => [thread(unread: 4)]),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('입질가즘'), findsOneWidget);
    expect(find.text('비공개 리그 질문이요'), findsOneWidget);
    expect(find.text('4'), findsOneWidget, reason: '안읽음 수가 보여야 한다');
  });

  testWidgets('안읽음이 0이면 배지를 달지 않는다', (tester) async {
    await tester.pumpWidget(host([
      inquiryThreadsProvider.overrideWith((ref) async => [thread()]),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('0'), findsNothing);
  });

  testWidgets('문의가 없으면 어디서 오는지 알려준다', (tester) async {
    await tester.pumpWidget(host([
      inquiryThreadsProvider.overrideWith((ref) async => <InquiryThread>[]),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('들어온 문의가 없습니다'), findsOneWidget);
    expect(find.textContaining('관리자에게 문의'), findsOneWidget);
  });

  testWidgets('못 불러오면 다시 시도할 수 있다', (tester) async {
    await tester.pumpWidget(host([
      inquiryThreadsProvider
          .overrideWith((ref) => Future<List<InquiryThread>>.error(
                Exception('SocketException: failed host lookup'),
              )),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('다시 시도'), findsOneWidget,
        reason: '없으면 앱을 껐다 켜는 것 말고는 길이 없다');
  });
}
