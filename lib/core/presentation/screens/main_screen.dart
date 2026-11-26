import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../router/app_router.dart';
import '../../theme/app_colors.dart';
import '../../widgets/confirm_dialog.dart';
import '../../../features/feed/presentation/providers/feed_tab_provider.dart';
import '../widgets/app_bottom_nav.dart';

class MainScreen extends ConsumerWidget {
  const MainScreen({super.key, required this.child});
  final Widget child;

  int _tabIndex(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    if (path.startsWith(AppRoutes.feed)) return 0;
    if (path.startsWith(AppRoutes.league)) return 1;
    if (path.startsWith(AppRoutes.myLeague)) return 2;
    if (path.startsWith(AppRoutes.ranking)) return 3;
    if (path.startsWith(AppRoutes.profile)) return 4;
    return 0;
  }

  /// 홈 탭은 두 번째 탭부터 하위 탭(피드 ↔ 중고거래) 토글로 동작한다.
  /// 이 동작은 Phase 3 이전과 동일하게 유지한다.
  void _onTabTap(BuildContext context, WidgetRef ref, int idx, int target) {
    switch (target) {
      case 0:
        if (idx == 0) {
          final cur = ref.read(feedSubTabProvider);
          ref.read(feedSubTabProvider.notifier).state = cur == 0 ? 1 : 0;
        } else {
          ref.read(feedSubTabProvider.notifier).state = 0;
          context.go(AppRoutes.feed);
        }
      case 1:
        context.go(AppRoutes.league);
      case 3:
        context.go(AppRoutes.ranking);
      case 4:
        context.go(AppRoutes.profile);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idx = _tabIndex(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (idx != 0) {
          context.go(AppRoutes.feed);
          return;
        }
        final shouldExit = await showConfirmDialog(
          context,
          title: '앱 종료',
          content: '앱을 종료하시겠습니까?',
          confirmText: '종료',
          confirmColor: AppColors.danger,
          icon: LucideIcons.power,
        );
        if (shouldExit) SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              bottom: AppBottomNav.reservedHeight(context),
              child: child,
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: AppBottomNav(
                activeIndex: idx,
                onTabTap: (target) => _onTabTap(context, ref, idx, target),
                onCenterTap: () => context.go(AppRoutes.myLeague),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
