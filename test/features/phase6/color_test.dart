import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — 하드코딩 색을 AppColors 토큰으로.
///
/// 영역별로 0 으로 내려가므로 래칫으로 관리한다. 선언된 수보다 많으면
/// 실패하고(새로 들어옴), 적어도 실패한다(선언을 내려야 한다).
///
/// 라이트 모드 분기(`isDark ? X : Y` 의 Y)도 센다 — 선행 판정으로
/// 라이트 쪽도 토큰화했다. 라이트 토큰(`lightBg`/`lightSurface`/
/// `lightText`/`lightTextSub`/`lightDivider`)이 이미 있으므로 갈 곳이
/// 있고, "다크 분기만 센다"는 중첩 삼항까지 파싱해야 해서 못 믿는다.
const ratchet = <String, int>{
  // Task 4 에서 0 이 되었다. 새로 들어오면 테스트가 잡는다.
};

void main() {
  test('영역별 하드코딩 색이 선언된 수와 정확히 같다', () {
    final actual = <String, int>{};
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        // 피드 카드는 phase6 이전 코드로 되돌렸다 (2026-11-30). 글자
        // 11px 등 토큰을 따르지 않는 것이 의도된 상태라 여기서 뺀다.
        // 되돌리기를 취소하면 이 줄도 같이 지운다.
        .where((f) => !_feedLegacy(f.path))) {
      final area = f.uri.pathSegments[2];
      var n = 0;
      for (final l in f.readAsLinesSync()) {
        if (l.trimLeft().startsWith('//')) continue;
        n += RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)').allMatches(l).length;
      }
      if (n > 0) actual[area] = (actual[area] ?? 0) + n;
    }

    final problems = <String>[];
    for (final e in actual.entries) {
      final want = ratchet[e.key] ?? 0;
      if (e.value != want) {
        problems.add('${e.key}: 선언 $want, 실제 ${e.value}');
      }
    }
    for (final e in ratchet.entries) {
      if (!actual.containsKey(e.key)) {
        problems.add('${e.key}: 선언 ${e.value}, 실제 0 — 래칫에서 지운다');
      }
    }
    expect(problems, isEmpty,
        reason: '토큰으로 바꾸고 래칫을 내린다:\n${problems.join("\n")}');
  });
}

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
