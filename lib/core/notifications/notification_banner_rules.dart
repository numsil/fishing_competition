import '../deep_link/deep_link_service.dart';

/// 알림 하나를 앱 안 배너로 띄워야 하는가. 띄워야 하면 **탭했을 때 갈
/// 라우트**, 아니면 null.
///
/// 라우트를 돌려주는 이유: 띄울지 판단하려면 어차피 라우트를 구해야 하고
/// (갈 곳이 없으면 띄울 이유도 없다), 호출부가 같은 계산을 또 하지 않게
/// 한다.
///
/// 안 띄우는 세 경우:
///
/// 1. **포그라운드가 아닐 때.** 백그라운드에서 받은 것이 복귀 순간 우르르
///    뜨면 알림이 아니라 방해다. 그쪽은 OS 푸시가 이미 맡고 있다.
/// 2. **라우트로 바꿀 수 없는 종류.** 띄워 봐야 탭할 곳이 없다.
/// 3. **이미 그 화면을 보고 있을 때.** 읽고 있는 대화 위에 그 대화 배너가
///    뜨는 것이 가장 거슬린다.
///
/// [openConversationId] 는 지금 열려 있는 쪽지 대화의 id (없으면 null).
/// 쪽지는 라우트가 `/dm` 하나뿐이라 경로만으로는 어느 대화인지 알 수 없다.
String? bannerRouteFor({
  required String type,
  String? targetId,
  String? actorId,
  required String currentPath,
  String? openConversationId,
  required bool isForeground,
}) {
  if (!isForeground) return null;

  final route = routeFromNotification(type, targetId, actorId: actorId);
  if (route == null) return null;

  // 쪽지는 경로로 판단하지 않는다. 모든 쪽지가 `/dm` 한 라우트를 쓰기
  // 때문에 경로만 보면 **목록에 있는 것과 그 대화를 읽는 것이 같아진다.**
  // 실제로 그랬다: 배너를 탭해 /dm 으로 간 뒤부터 쪽지 배너가 전부
  // 삼켜져서, 사용자에게는 "한 번만 오고 안 온다" 로 보였다.
  // 삼키는 것은 **읽고 있는 바로 그 대화**뿐이다.
  if (type == 'dm') {
    if (targetId != null && targetId == openConversationId) return null;
    return route;
  }

  if (_isViewing(currentPath, route)) return null;

  return route;
}

/// [currentPath] 가 [route] 와 같은 화면인가.
///
/// 쿼리(`/dm?x=1`)는 떼고 본다.
///
/// 하위 경로를 같은 화면으로 묶는 것은 **구체적인 대상을 가리키는 라우트**
/// 에만 적용한다. `/post/p1` 과 `/post/p1/comments` 는 같은 글이지만,
/// `/dm` 은 **목록**이고 `/dm/chat` 은 그 안의 대화다. 접두사만 보면 A 와
/// 대화하는 동안 B 가 보낸 쪽지를 통째로 삼킨다.
///
/// 구분 기준은 경로 조각 수다. `/dm`(1조각)은 목록, `/post/p1`(2조각)은
/// 대상 하나. 경계는 반드시 `/` 에서 끊는다 — `/post/p1` 과 `/post/p12` 는
/// 다른 글이다.
bool _isViewing(String currentPath, String route) {
  final path = currentPath.split('?').first;
  if (path == route) return true;

  final segments = route.split('/').where((s) => s.isNotEmpty).length;
  if (segments < 2) return false;

  return path.startsWith('$route/');
}
