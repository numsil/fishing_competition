import 'league_model.dart';

/// 리그 목록 상단에 고정할 **나의 리그**.
///
/// 전체 목록은 `created_at` 역순 페이지네이션이라, 내가 참여중인 리그가
/// 뒤 페이지에 있으면 스크롤해서 불러올 때까지 아예 보이지 않는다. 그래서
/// 목록을 재정렬하는 것으로는 해결되지 않고, 내 리그를 따로 받아 위에
/// 붙여야 한다.
///
/// **끝난 리그는 고정하지 않는다.** 회차가 쌓일수록 상단이 과거 대회로
/// 막혀서, 고치려던 불편("참여중인 리그가 뒤로 밀린다")이 그대로 돌아온다.
/// 종료·취소된 내 리그는 아래 전체 목록에 그대로 남는다.
///
/// 순서: 진행중 → 모집중, 각각 시작이 빠른 순. 시작 시각까지 같으면 id
/// 순으로 고정한다 — 같은 목록을 두 번 그려도 자리가 바뀌지 않아야 한다.
List<League> pinnedMyLeagues({
  required List<League> hosted,
  required List<League> participated,
}) {
  // 호스트는 자기 리그의 승인된 참가자이기도 하므로 두 목록에 같이 들어온다.
  final byId = <String, League>{};
  for (final l in [...hosted, ...participated]) {
    if (_pinRank(l.status) == null) continue;
    byId.putIfAbsent(l.id, () => l);
  }

  final result = byId.values.toList();
  result.sort((a, b) {
    final byStatus = _pinRank(a.status)!.compareTo(_pinRank(b.status)!);
    if (byStatus != 0) return byStatus;
    final byStart = a.startTime.compareTo(b.startTime);
    if (byStart != 0) return byStart;
    return a.id.compareTo(b.id);
  });
  return result;
}

/// 고정 순위. null 이면 고정하지 않는 상태다.
int? _pinRank(String status) => switch (status) {
      'in_progress' => 0,
      'recruiting' => 1,
      _ => null,
    };

/// '승인 대기' 배지를 붙일 리그 id.
///
/// 고정된 리그에만 붙인다. 승인 대기 상태로 리그가 종료·취소되면 고정에서
/// 빠져 아래 전체 목록에 남는데, 거기에 '승인 대기' 를 붙이면 이미 끝난
/// 대회의 승인을 기다리는 것처럼 보인다.
Set<String> pendingPinnedIds({
  required List<League> pinned,
  required List<League> pending,
}) {
  final pendingIds = {for (final l in pending) l.id};
  return {
    for (final l in pinned)
      if (pendingIds.contains(l.id)) l.id,
  };
}
