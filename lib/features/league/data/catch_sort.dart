// 참가자 조과 목록의 정렬 규칙. 순수 함수만 둔다.
//
// 정렬은 서버에 다시 묻지 않고 이미 받아 온 목록 안에서 한다 — 버튼을
// 누를 때마다 쿼리가 나가면 같은 데이터를 두 번 받는다. 목록은
// `getUserLeaguePosts` 가 한 사람 것만, 최신순으로 주고 온다.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../feed/data/post_model.dart';

/// 목록을 어떤 순서로 보여줄지.
enum CatchSortOrder {
  /// 잡은 순서. 서버가 준 순서(최신 먼저) 그대로.
  caught,

  /// 큰 순서. 제일 큰 것이 맨 위.
  size,
}

/// 크기를 무엇으로 재는가.
enum CatchSizeKey { length, weight }

/// 지금 고른 정렬. 앱이 켜져 있는 동안 유지된다.
///
/// 화면 안에 들고 있으면 참가자를 옮겨 다닐 때마다 잡은 순서로 되돌아가,
/// 큰 순서로 보려면 사람마다 다시 눌러야 한다. 앱을 완전히 끄면 초기화된다
/// (마켓 목록·격자 전환과 같은 방식).
final catchSortOrderProvider =
    StateProvider<CatchSortOrder>((ref) => CatchSortOrder.caught);

/// 이 리그에서 '크기' 가 길이인지 무게인지.
///
/// 무게 리그만 무게로 잰다. `최대어`·`합산 길이`·`마릿수` 는 모두 길이
/// 계열이고, 모르는 규칙이 내려와도 길이로 본다 — 서버에 새 규칙이
/// 생겼다고 화면이 멈추면 안 된다.
CatchSizeKey sizeKeyRule(String rule) =>
    rule == '무게' ? CatchSizeKey.weight : CatchSizeKey.length;

/// 크기 비교에 쓸 값. 안 적힌 조과는 null 이다.
///
/// 무게 기준일 때 무게가 없다고 길이로 대신하지 않는다. 두 단위를 한 줄에
/// 섞으면 60cm 가 60g 아래에 서는 식의 거짓 순서가 나온다.
double? _sizeOf(Post post, CatchSizeKey key) =>
    key == CatchSizeKey.weight ? post.weight : post.length;

/// [posts] 를 [order] 대로 줄 세운 **새 리스트**를 준다.
///
/// 원본은 건드리지 않는다 — 리버팟이 들고 있는 목록을 제자리에서 뒤집으면
/// 캐시에 남아 다른 화면까지 따라 바뀐다.
List<Post> sortCatches(
  List<Post> posts,
  CatchSortOrder order,
  CatchSizeKey sizeKey,
) {
  if (order == CatchSortOrder.caught) return List.of(posts);

  return List.of(posts)
    ..sort((a, b) {
      final x = _sizeOf(a, sizeKey);
      final y = _sizeOf(b, sizeKey);

      // 값이 없는 조과는 크기와 무관하게 맨 아래로. 큰 고기를 보러 온
      // 사람이 빈 칸부터 보게 두지 않는다.
      if (x == null && y != null) return 1;
      if (x != null && y == null) return -1;

      if (x != null && y != null && x != y) return y.compareTo(x);

      // 비기면 최근에 잡은 것이 위로. Dart 의 sort 는 같은 값의 순서를
      // 보장하지 않아, 이 갈래가 없으면 누를 때마다 순서가 달라진다.
      return b.createdAt.compareTo(a.createdAt);
    });
}
