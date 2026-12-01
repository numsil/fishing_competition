import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// 버튼 속 장식 아이콘을 막는다.
///
/// `"조과 사진 등록"` 옆의 카메라, `"팀 추가"` 옆의 +, `"거절"` 옆의 X —
/// 글자가 이미 말한 것을 그림이 되풀이하면 버튼이 번잡해진다.
/// 라벨이 전하지 못하는 의미(복사·외부 링크·공유)만 아이콘을 쓴다.
///
/// 래칫은 0 이다. 정말 필요한 아이콘이 생기면 그 줄에 이유를 주석으로
/// 남기고 이 숫자를 올린다 — 조용히 늘어나지는 않게.
const _allowed = 0;

/// `AppButton(` 호출부 하나의 범위를 괄호 균형으로 잡는다.
/// 줄 수로 자르면 창이 다음 위젯까지 넘어가 `AppIconButton` 의 아이콘을
/// `AppButton` 것으로 잘못 신고한다 (실제로 겪었다).
List<String> _iconArgsIn(List<String> lines) {
  final found = <String>[];
  // `AppIconButton(` 이 `AppButton(` 을 품으므로 앞 글자를 막는다.
  final head = RegExp(r'(?<![A-Za-z])AppButton\(');
  final iconArg = RegExp(r'^\s*icon:\s*LucideIcons\.\w+,\s*$');

  for (var i = 0; i < lines.length; i++) {
    final m = head.firstMatch(lines[i]);
    if (m == null) continue;

    var depth = 0;
    var started = false;
    for (var j = i; j < lines.length; j++) {
      // 첫 줄은 `AppButton(` 의 여는 괄호부터 센다.
      final from = j == i ? m.end - 1 : 0;
      for (var k = from; k < lines[j].length; k++) {
        final ch = lines[j][k];
        if (ch == '(') {
          depth++;
          started = true;
        } else if (ch == ')') {
          depth--;
        }
      }
      if (j > i && iconArg.hasMatch(lines[j])) {
        found.add('${j + 1} → ${lines[j].trim()}');
      }
      if (started && depth <= 0) break;
    }
  }
  return found;
}

void main() {
  test('lib/features 의 AppButton 은 장식 아이콘을 받지 않는다', () {
    final found = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        // 피드 카드는 phase6 이전 코드로 되돌렸다 (2026-11-30). 글자
        // 11px 등 토큰을 따르지 않는 것이 의도된 상태라 여기서 뺀다.
        // 되돌리기를 취소하면 이 줄도 같이 지운다.
        .where((f) => !_feedLegacy(f.path))) {
      for (final hit in _iconArgsIn(f.readAsLinesSync())) {
        found.add('${f.path}:$hit');
      }
    }
    expect(
      found.length,
      _allowed,
      reason: '라벨이 이미 말하는 것을 아이콘이 되풀이한다. 지울 것:\n'
          '${found.join("\n")}',
    );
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
