import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — TextStyle 직접 생성을 AppTextStyles 토큰으로.
///
/// 크기가 18종이라 위계가 없었다. 토큰은 7단이고, 새 TextStyle 을
/// 만들면 테마의 Pretendard fontFamily 를 잃으므로 copyWith 로만 파생한다.
///
/// 남은 26곳은 **크기를 갖지 않는 부분 덮어쓰기**다 —
/// `Text('…', style: TextStyle(color: sub))` 처럼 색이나 굵기만 바꾸고
/// 크기는 테마(`bodyMedium` = `bodySm`)에서 물려받는다. 토큰으로 바꾸면
/// 크기가 명시되면서 ListTile·TextSpan 의 상속이 끊긴다. 테마에 맡기는
/// 쪽이 옳으므로 남긴다. 늘어나면 테스트가 잡는다.
const ratchet = <String, int>{
  'league': 9,
  'ranking': 4,
  'my_league': 1,
  'verification': 1,
  // feed 는 목록에 없다. feed_screen.dart 와 widgets/comment_sheet.dart 를
  // 검사에서 빼고 나니 남는 것이 없어졌다 (phase6 이전으로 되돌린 카드 계열).
  'auth': 1,
  'marketplace': 1,
  'profile': 1,
  'dm': 1,
  'notifications': 1,
  'upload': 1,
};

void main() {
  test('영역별 TextStyle 직접 생성이 선언된 수와 정확히 같다', () {
    final actual = <String, int>{};
    for (final f in _dartFiles()) {
      final area = f.uri.pathSegments[2];
      var n = 0;
      for (final l in f.readAsLinesSync()) {
        if (l.trimLeft().startsWith('//')) continue;
        n += RegExp(r'(?<![A-Za-z.])TextStyle\(').allMatches(l).length;
      }
      if (n > 0) actual[area] = (actual[area] ?? 0) + n;
    }

    final problems = <String>[];
    for (final e in actual.entries) {
      final want = ratchet[e.key] ?? 0;
      if (e.value != want) problems.add('${e.key}: 선언 $want, 실제 ${e.value}');
    }
    for (final e in ratchet.entries) {
      if (!actual.containsKey(e.key)) {
        problems.add('${e.key}: 선언 ${e.value}, 실제 0 — 래칫에서 지운다');
      }
    }
    expect(problems, isEmpty,
        reason: 'AppTextStyles 토큰으로 바꾸고 래칫을 내린다:\n'
            '${problems.join("\n")}');
  });

  test('lib/features 에 fontSize 숫자가 없다 — 크기는 토큰이 정한다', () {
    final bad = <String>[];
    for (final f in _dartFiles()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (RegExp(r'fontSize:\s*[0-9]').hasMatch(lines[i])) {
          bad.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: '7단 토큰 중 가까운 것을 쓴다:\n${bad.take(40).join("\n")}');
  });

  test('lib/features 에 w800 / w900 이 없다 — 토큰 상한은 w700', () {
    final bad = <String>[];
    for (final f in _dartFiles()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (RegExp(r'FontWeight\.w[89]00').hasMatch(lines[i])) {
          bad.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'w700 으로 낮춘다. 더 강조해야 하면 굵기가 아니라 '
            '크기 한 단계 위 토큰을 쓴다:\n${bad.take(40).join("\n")}');
  });
}

Iterable<File> _dartFiles() => Directory('lib/features')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    // 피드 카드는 phase6 이전 코드로 되돌렸다 (2026-11-30). 글자
    // 11px 등 토큰을 따르지 않는 것이 의도된 상태라 여기서 뺀다.
    // 되돌리기를 취소하면 이 줄도 같이 지운다.
    .where((f) => !_feedLegacy(f.path));

/// phase6 면제 — 피드 카드 계열.
///
/// 피드 카드는 phase6 적용 후 되돌렸다(67e1522). 그 코드가 쓰는 옛 색·
/// 크기를 가드가 잡지 않도록 feed_screen.dart 를 면제해 왔다.
/// 댓글 시트를 widgets/comment_sheet.dart 로 꺼내면서(두 화면이 따로
/// 놀던 것을 합치느라) **같은 코드**가 면제 밖으로 나왔다. 코드가 나빠진
/// 것이 아니라 자리만 옮긴 것이므로 면제도 같이 옮긴다.
bool _feedLegacy(String path) =>
    path.endsWith('feed/presentation/screens/feed_screen.dart') ||
    path.endsWith('feed/presentation/widgets/comment_sheet.dart') ||
    path.endsWith('feed/presentation/widgets/post_card.dart');
