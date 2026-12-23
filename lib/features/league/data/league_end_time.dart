/// 자동 종료 시각 문구.
///
/// 시각은 서버가 계산해 리그와 함께 내려준 값(`League.autoEndAt`)을 그대로 쓴다.
/// 규칙(끝나는 날 23:59, 최소 1시간 뒤)을 앱이 따로 들고 있으면 서버 규칙을
/// 바꾸는 날 문구가 틀린다. 값이 없으면(목록·옛 캐시) 시각을 뺀 문장을 쓴다.
library;

/// '오늘 23:59' · '내일 00:30' · '12/25 23:59'. 둘 다 화면 시간대 시각이다.
String formatAutoEnd(DateTime at, DateTime now) {
  final hm = '${_two(at.hour)}:${_two(at.minute)}';
  if (_sameDay(at, now)) return '오늘 $hm';
  if (_sameDay(at, DateTime(now.year, now.month, now.day + 1))) return '내일 $hm';
  return '${at.month}/${at.day} $hm';
}

/// 끝나는 시각이 지난 진행중 리그에서 '조과 사진 등록' 버튼 대신 띄우는 한 줄.
String pastEndNotice(DateTime? autoEndAt, DateTime now) {
  const head = '대회 시간이 끝났어요 · ';
  if (autoEndAt == null) {
    return '$head찍어 둔 사진은 대회가 마감되기 전에 보관함에서 올려 주세요';
  }
  if (!now.isBefore(autoEndAt)) return '$head곧 마감돼요';
  return '$head찍어 둔 사진은 ${formatAutoEnd(autoEndAt, now)}까지 보관함에서 올릴 수 있어요';
}

/// 블라인드 탭 안내 카드의 본문.
String blindNoticeBody(DateTime? autoEndAt, DateTime now) {
  const base = '순위와 조과는 대회가 끝나면 공개돼요';
  if (autoEndAt == null) return base;
  if (!now.isBefore(autoEndAt)) return '$base · 곧 공개돼요';
  return '$base · 늦어도 ${formatAutoEnd(autoEndAt, now)}';
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _two(int n) => n.toString().padLeft(2, '0');
