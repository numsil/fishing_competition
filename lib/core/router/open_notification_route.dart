import 'package:go_router/go_router.dart';

import 'app_router.dart';

/// 알림·딥링크로 [route] 를 연다. **뒤로가기가 살아 있게.**
///
/// `go()` 를 쓰면 안 된다. `/dm` 과 `/notifications` 는 ShellRoute **밖**
/// 이라 `go()` 가 스택을 통째로 갈아치운다 — 돌아갈 곳이 없어져 안드로이드
/// 에서 뒤로가기가 앱을 꺼 버린다. 보던 화면 위에 얹어야 뒤로 나올 수 있다.
///
/// 다만 콜드 스타트로 알림을 탭한 경우는 얹으면 안 된다. 그때는 아직
/// 스플래시(또는 로그인)뿐이라, 얹으면 뒤로가기가 스플래시로 돌아간다.
/// 그 경우에만 바꿔 끼운다.
void openNotificationRoute(GoRouter router, String route) {
  final cfg = router.routerDelegate.currentConfiguration;

  // currentConfiguration.uri 는 베이스 경로라 push 로 올린 화면을 반영하지
  // 않는다. 맨 위 match 가 실제로 보이는 화면이다.
  final current =
      cfg.matches.isEmpty ? cfg.uri.path : cfg.matches.last.matchedLocation;

  // 이미 그 화면이면 또 얹지 않는다 — 같은 알림을 두 번 탭하면 같은 화면이
  // 두 장 쌓여 뒤로가기를 두 번 눌러야 한다.
  if (current == route) return;

  const noBackTarget = {AppRoutes.splash, AppRoutes.login, AppRoutes.signup};
  if (noBackTarget.contains(current)) {
    router.go(route);
    return;
  }

  router.push(route);
}
