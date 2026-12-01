import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — Phase 2 에서 대체된 위젯의 호출부를 옮긴다.
///
/// Task 9 가 `info_chip.dart` · `section_label.dart` 와 `stat_widgets.dart`
/// 의 `StatNumber`/`StatBox` 를 지울 수 있으려면 먼저 여기가 0 이어야 한다.
void main() {
  const obsolete = [
    'InfoChipFilled',
    'InfoChip',
    'SectionLabel',
    'StatNumber',
    'StatBox',
  ];

  test('lib/features 에 폐기 위젯 참조가 없다', () {
    final bad = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        // 피드 카드는 phase6 이전 코드로 되돌렸다 (2026-11-30). 글자
        // 11px 등 토큰을 따르지 않는 것이 의도된 상태라 여기서 뺀다.
        // 되돌리기를 취소하면 이 줄도 같이 지운다.
        .where((f) => !_feedLegacy(f.path))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (lines[i].trimLeft().startsWith('///')) continue;
        for (final w in obsolete) {
          if (RegExp('\\b$w\\b').hasMatch(lines[i])) {
            bad.add('${f.path}:${i + 1} → $w');
          }
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'AppSectionHeader / StatBlock / ProfileStatTile 로 옮긴다:\n'
            '${bad.join("\n")}');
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
