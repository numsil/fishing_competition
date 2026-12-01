import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — 탭되는 요소는 AppTappable 계열을 거친다.
///
/// raw GestureDetector/InkWell 은 눌림 반응이 없거나 제각각이어서
/// "눌렸는지 모르겠는" 느낌을 만든다. AppTappable 은 90ms 눌림 표시 +
/// 0.98 축소 + 44px 최소 히트 영역을 한 곳에서 준다.
///
/// 진짜 제스처(드래그·스와이프·더블탭·핀치)만 예외이고, 그 경우
/// 바로 윗줄에 `// 제스처 예외:` 주석을 단다.
void main() {
  test('raw 탭 요소는 제스처 예외 주석을 달고 있다', () {
    final bad = <String>[];
    for (final f in _dartFiles()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        if (l.trimLeft().startsWith('//')) continue;
        if (!RegExp(r'(?<![A-Za-z])(GestureDetector|InkWell)\(').hasMatch(l)) {
          continue;
        }
        var excused = false;
        for (var k = i - 1; k >= 0 && k >= i - 3; k--) {
          if (lines[k].contains('제스처 예외:')) {
            excused = true;
            break;
          }
        }
        if (!excused) bad.add('${f.path}:${i + 1}');
      }
    }
    expect(bad, isEmpty,
        reason: 'AppTappable / AppIconButton / AppButton / AppListRow 로 '
            '바꾸거나, 진짜 제스처면 `// 제스처 예외: <무엇>` 주석을 '
            '단다:\n${bad.take(40).join("\n")}');
  });

  test('제스처 예외 주석은 실제 제스처 콜백과 함께만 쓰인다', () {
    // 주석만 달아 검사를 통과시키는 것을 막는다.
    final gesture = RegExp(r'on(?:Pan|HorizontalDrag|VerticalDrag|Scale)'
        r'(?:Start|Update|End|Down|Cancel)|onDoubleTap|onLongPressStart|'
        r'onLongPressMoveUpdate|onLongPressEnd|onTapDown|onTapUp|onTapCancel');
    final bad = <String>[];
    for (final f in _dartFiles()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].contains('제스처 예외:')) continue;
        final window = lines
            .sublist(i, i + 12 > lines.length ? lines.length : i + 12)
            .join('\n');
        if (!gesture.hasMatch(window)) bad.add('${f.path}:${i + 1}');
      }
    }
    expect(bad, isEmpty,
        reason: '예외 주석 아래 12줄에 제스처 콜백이 없다 — AppTappable 로 '
            '바꿔야 할 자리다:\n${bad.join("\n")}');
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
