import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 리그를 읽는 select 는 칸을 하나하나 적는다. 새 칸을 한 곳이라도 빠뜨리면
/// 그 화면에서만 블라인드가 꺼진 리그로 보인다 — 그래서 소스에서 직접 센다.
///
/// `auto_end_at`(서버가 계산해 주는 자동 종료 시각)은 리그 하나를 읽는 곳
/// (getLeague)에만 적는다. 그 시각을 쓰는 화면(리그 상세·리그 관리)이 모두
/// 그것으로 읽고, 묶어 읽기 안의 계산된 칸은 문서로 확인되지 않았다.
const _files = [
  'lib/features/league/data/league_repository.dart',
  'lib/features/my_league/data/my_league_repository.dart',
];

/// 줄을 넘겨 이어 붙인 문자열 조각('…' '…')을 하나로 합친다.
String _joined(String src) => src.replaceAll(RegExp(r"'\s*\n\s*'"), '');

List<String> _leagueSelects() {
  final out = <String>[];
  for (final f in _files) {
    final src = _joined(File(f).readAsStringSync());
    out.addAll(RegExp(r"'([^']*\bid, host_id, title\b[^']*)'")
        .allMatches(src)
        .map((m) => m.group(1)!));
  }
  return out;
}

void main() {
  test('리그를 읽는 select 는 다섯 곳이고 모두 is_blind 를 읽는다', () {
    final selects = _leagueSelects();
    expect(selects, hasLength(5));
    for (final s in selects) {
      expect(s, contains('is_blind'), reason: s);
    }
  });

  test('리그 하나 읽기(getLeague)만 auto_end_at 을 읽는다', () {
    final selects = _leagueSelects();
    final single =
        selects.where((s) => s.startsWith('id, host_id, title, description'));
    expect(single, hasLength(1));
    expect(single.single, contains('auto_end_at'));
    final others = selects.where((s) => !single.contains(s));
    for (final s in others) {
      expect(s, isNot(contains('auto_end_at')), reason: s);
    }
  });

  test('만들기는 is_blind 를 보내고, 수정은 값이 있을 때만 보낸다', () {
    final src = File(_files.first).readAsStringSync();
    expect(src, contains("'is_blind': isBlind,"));
    expect(src, contains("if (isBlind != null) update['is_blind'] = isBlind;"));
  });
}
