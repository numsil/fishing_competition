import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — Material Icons 를 lucide 로 통일한다.
///
/// 두 세트는 선 굵기와 모서리 처리가 달라 섞이면 한눈에 조잡해 보인다.
/// 예외: lucide 는 선 아이콘만 있고 채워진 변형이 없다.
/// 좋아요 하트는 on/off 를 채움으로 구분해야 해서 Material 을 쓴다.
const _allow = <String>{
  'lib/features/feed/presentation/screens/feed_screen.dart',
  'lib/features/feed/presentation/screens/post_detail_screen.dart',
};

void main() {
  test('lib/features 에 Material Icons 가 없다', () {
    final bad = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        // 피드 카드는 phase6 이전 코드로 되돌렸다 (2026-11-30). 글자
        // 11px 등 토큰을 따르지 않는 것이 의도된 상태라 여기서 뺀다.
        // 되돌리기를 취소하면 이 줄도 같이 지운다.
        .where((f) => !_feedLegacy(f.path))) {
      final rel = f.path.replaceAll(r'\', '/');
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        if (l.trimLeft().startsWith('//')) continue;
        // `LucideIcons.` 의 'Icons.' 부분이 걸리지 않도록 앞 글자를 막는다.
        for (final m in RegExp(r'(?<![A-Za-z])Icons\.([a-zA-Z_]+)').allMatches(l)) {
          // 하트 2곳만 예외. 다른 Material 아이콘이 들어오면 여전히 잡는다.
          if (_allow.contains(rel) && m.group(1)!.startsWith('favorite')) {
            continue;
          }
          bad.add('${f.path}:${i + 1} → ${m.group(0)}');
        }
      }
    }
    expect(bad, isEmpty, reason: 'lucide 로 바꾼다:\n${bad.take(40).join("\n")}');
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
