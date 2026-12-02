import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/notifications/notification_banner_service.dart';

/// 대화 화면이 '읽는 중' 표시를 **반드시 거둬야 한다.**
///
/// 안 거두면 그 대화의 쪽지가 다른 화면에서도 영영 안 뜬다 — 사용자에게는
/// "알림이 아예 안 온다" 로 보인다. 그런데 거두는 코드가 `dispose()` 안에
/// 있어서, 위젯이 떼어지는 중에 provider 를 쓰는 게 되고 Riverpod 이 이를
/// 거부하면 조용히 안 지워진다.
class _Chat extends ConsumerStatefulWidget {
  const _Chat({required this.conversationId});
  final String conversationId;

  @override
  ConsumerState<_Chat> createState() => _ChatState();
}

class _ChatState extends ConsumerState<_Chat> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(openDmConversationIdProvider.notifier).state =
          widget.conversationId;
    });
  }

  // dispose() 가 아니라 deactivate(). dispose 에서 ref 를 쓰면
  // "Cannot use ref after the widget was disposed" 로 터진다.
  // 그리고 해체 중에 바로 상태를 바꾸면 듣고 있던 쪽이 터지므로
  // (StateNotifierListenerError) 프레임이 끝난 뒤로 미룬다.
  @override
  void deactivate() {
    final notifier = ref.read(openDmConversationIdProvider.notifier);
    final id = widget.conversationId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (notifier.mounted && notifier.state == id) notifier.state = null;
    });
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('대화'));
}

void main() {
  testWidgets('대화 화면을 나가면 읽는 중 표시가 거둬진다', (tester) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: _Chat(conversationId: 'conv1')),
    ));
    await tester.pump();
    expect(c.read(openDmConversationIdProvider), 'conv1');

    // 화면을 뗀다 (뒤로가기와 같다).
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: Scaffold(body: Text('피드'))),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull,
        reason: 'dispose 에서 provider 를 쓰다 터지면 조용히 안 지워진다');
    expect(c.read(openDmConversationIdProvider), isNull,
        reason: '남아 있으면 그 대화의 쪽지가 영영 안 뜬다');
  });
}
