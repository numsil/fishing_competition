import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_spacing.dart';
import 'notification_banner.dart';
import 'notification_banner_rules.dart';
import 'notification_banner_service.dart';

/// 앱 전체 위에 알림 배너를 띄우는 자리.
///
/// `MaterialApp.router` 의 `builder` 가 감싼다. 거기서 받는 `child` 가
/// Navigator 이므로, 그 위에 `Stack` 으로 얹으면 **셸 위에 띄운 전체화면과
/// 다이얼로그 위에서도** 보인다. `OverlayEntry` 를 직접 넣는 방법도 같은
/// 결과지만, 이쪽이 생명주기가 단순하고 위젯 테스트로 확인할 수 있다.
class NotificationBannerHost extends ConsumerStatefulWidget {
  const NotificationBannerHost({
    super.key,
    required this.router,
    required this.child,
  });

  /// 라우터를 **주입받는다**. 이 위젯은 `MaterialApp.router` 의 `builder` 가
  /// 짓는데, 그 builder 의 context 는 Router 의 **부모**다. `InheritedGoRouter`
  /// 는 Router 아래에 깔리므로 `GoRouter.maybeOf(context)` 는 첫 프레임만이
  /// 아니라 **언제나** null 이다. 그대로 뒀더니 탭이 터지고(`context.go`),
  /// '보고 있는 화면이면 안 띄움' 규칙이 통째로 죽어 있었다.
  final GoRouter router;

  final Widget child;

  /// 떠 있는 시간. 읽고 판단하기에 충분하되 길어서 거슬리지 않을 만큼.
  static const visible = Duration(seconds: 4);

  @override
  ConsumerState<NotificationBannerHost> createState() =>
      _NotificationBannerHostState();
}

class _NotificationBannerHostState
    extends ConsumerState<NotificationBannerHost>
    with SingleTickerProviderStateMixin {
  /// `late final` 로 두면 안 된다. 배너가 한 번도 안 뜬 세션에서는
  /// 그때까지 만들어지지 않은 채로 dispose 에 들어가고, 거기서 처음
  /// 생성되면서 `vsync: this` 가 이미 떼어낸 위젯의 context 를 뒤진다
  /// ("Looking up a deactivated widget's ancestor is unsafe"). initState
  /// 에서 만든다.
  late final AnimationController _ctrl;

  BannerPayload? _current;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  /// 새 알림을 띄운다. 이미 떠 있으면 **내용만 바꾸고 시간을 다시 센다** —
  /// 줄을 세우면 셔플 스낵바처럼 한참 동안 차례로 뜬다.
  void _show(BannerPayload p) {
    _hideTimer?.cancel();
    setState(() => _current = p);
    _ctrl.forward();
    _hideTimer = Timer(NotificationBannerHost.visible, _hide);
  }

  void _hide() {
    _hideTimer?.cancel();
    if (!mounted) return;
    _ctrl.reverse().whenComplete(() {
      if (mounted) setState(() => _current = null);
    });
  }

  /// 지금 보고 있는 경로.
  ///
  /// `currentConfiguration.uri` 를 쓰면 **안 된다.** 그건 베이스 경로라,
  /// push 로 올린 화면이 반영되지 않는다 (피드에서 글을 push 로 열면
  /// 여전히 `/feed` 라고 답한다). 앱은 상세 화면을 대부분 push 로 여니
  /// '보고 있는 화면이면 안 띄움' 이 그 경우 전부 헛돌았다.
  /// 맨 위에 올라와 있는 match 가 실제로 보이는 화면이다.
  String _currentPath() {
    final cfg = widget.router.routerDelegate.currentConfiguration;
    return cfg.matches.isEmpty ? cfg.uri.path : cfg.matches.last.matchedLocation;
  }

  /// 앱이 화면에 떠 있는가. 상태를 모르면 떠 있는 것으로 본다 —
  /// 앱이 막 떠서 아직 알려지지 않은 순간에 알림을 삼키지 않게.
  bool _isForeground() {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  void _onTap(BannerPayload p) {
    final route = bannerRouteFor(
      type: p.type,
      targetId: p.targetId,
      actorId: p.actorId,
      currentPath: _currentPath(),
      openConversationId: ref.read(openDmConversationIdProvider),
      isForeground: true,
    );
    _hide();
    if (route == null) return;
    // go() 가 아니라 push(). /dm 과 /notifications 는 ShellRoute **밖**이라
    // go() 를 쓰면 스택을 통째로 갈아치워 돌아갈 곳이 없어진다 — 실기기에서
    // 배너를 탭해 들어가면 뒤로가기 자체가 먹지 않았다. 보던 화면 위에
    // 얹어야 뒤로 나올 수 있다.
    widget.router.push(route);
  }

  @override
  Widget build(BuildContext context) {
    // 로그인 동안 구독을 살려 둔다.
    ref.watch(notificationBannerSyncProvider);

    ref.listen<BannerPayload?>(bannerPayloadProvider, (_, next) {
      if (next == null) return;
      // 띄울지는 규칙이 정한다. 보고 있는 화면의 알림이면 건너뛴다.
      final route = bannerRouteFor(
        type: next.type,
        targetId: next.targetId,
        actorId: next.actorId,
        currentPath: _currentPath(),
        openConversationId: ref.read(openDmConversationIdProvider),
        isForeground: _isForeground(),
      );
      if (route == null) return;
      _show(next);
    });

    final current = _current;

    return Stack(
      children: [
        widget.child,
        if (current != null)
          Positioned(
            left: AppSpacing.xl,
            right: AppSpacing.xl,
            top: 0,
            child: SafeArea(
              bottom: false,
              // Navigator **옆**에 얹히는 위젯이라 Material 조상이 없다.
              // 그 안의 Text 는 Flutter 가 노란 이중선을 쳐서 그린다
              // (실기기에서 보였다). 색은 배너가 직접 칠하므로 투명으로.
              child: Material(
                type: MaterialType.transparency,
                child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, -1.2),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic),
                ),
                  child: NotificationBanner(
                    payload: current,
                    onTap: () => _onTap(current),
                    onDismiss: _hide,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
