import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 검색칸 아래 패널을 끌면 그냥 닫히던 버그의 재현과 고침.
///
/// 원인은 **스크롤 알림이 거슬러 올라가는 것**이었다. `OverlayPortal` 의
/// 자식은 렌더 트리에서는 따로 그려지지만 **엘리먼트 트리에서는 그대로
/// 자식**이다. 그래서 패널 목록을 끌면 그 `ScrollUpdateNotification` 이
/// 피드의 `CustomScrollView` 까지 올라가고, 피드는
/// `keyboardDismissBehavior.onDrag` 라 "사용자가 피드를 끌었다" 로 보고
/// 키보드를 닫는다. 포커스가 풀리면 패널도 사라진다.
///
/// 리그 초대에서 멀쩡해 보였던 건 그 화면 뒤 목록이 `manual` 이라서다.
/// 새는 것은 똑같았다.
Widget _harness({required bool blockNotifications, required FocusNode focus}) {
  final link = LayerLink();
  final portal = OverlayPortalController()..show();

  Widget overlay(BuildContext ctx) {
    Widget panel = SizedBox(
      width: 300,
      height: 200,
      child: Material(
        child: ListView.builder(
          itemCount: 30,
          itemBuilder: (_, i) => SizedBox(height: 56, child: Text('사람 $i')),
        ),
      ),
    );
    if (blockNotifications) {
      panel = NotificationListener<ScrollNotification>(
        onNotification: (_) => true,
        child: panel,
      );
    }
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (_) => focus.unfocus(),
          ),
        ),
        CompositedTransformFollower(
          link: link,
          targetAnchor: Alignment.bottomLeft,
          followerAnchor: Alignment.topLeft,
          child: panel,
        ),
      ],
    );
  }

  return MaterialApp(
    home: Scaffold(
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: CompositedTransformTarget(
              link: link,
              child: OverlayPortal(
                controller: portal,
                overlayChildBuilder: overlay,
                child: TextField(focusNode: focus),
              ),
            ),
          ),
          SliverList.builder(
            itemCount: 40,
            itemBuilder: (_, i) => SizedBox(height: 80, child: Text('글 $i')),
          ),
        ],
      ),
    ),
  );
}

Future<bool> _focusSurvivesDrag(WidgetTester tester,
    {required bool blockNotifications}) async {
  final focus = FocusNode();
  await tester.pumpWidget(
      _harness(blockNotifications: blockNotifications, focus: focus));
  await tester.pumpAndSettle();

  focus.requestFocus();
  await tester.pumpAndSettle();
  expect(focus.hasFocus, isTrue);

  // 패널 한가운데를 끌어올린다.
  await tester.dragFrom(const Offset(150, 150), const Offset(0, -150));
  await tester.pumpAndSettle();

  final kept = focus.hasFocus;
  focus.dispose();
  return kept;
}

void main() {
  testWidgets('패널을 끌어도 검색칸 포커스가 유지된다', (tester) async {
    expect(
      await _focusSurvivesDrag(tester, blockNotifications: true),
      isTrue,
      reason: '포커스가 풀리면 패널이 닫힌다 — 끌어서 아래를 볼 수가 없다',
    );
  });

  testWidgets('막지 않으면 포커스가 풀린다 — 이 테스트가 버그를 재현한다',
      (tester) async {
    expect(
      await _focusSurvivesDrag(tester, blockNotifications: false),
      isFalse,
      reason: '패널 스크롤이 피드까지 올라가 키보드를 닫는다',
    );
  });
}
