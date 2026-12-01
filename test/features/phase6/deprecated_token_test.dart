import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — lib/features 의 폐기 토큰 참조가 0 이어야 한다.
///
/// 별칭의 값은 새 토큰과 같으므로 이 치환은 화면을 바꾸지 않는다.
/// Task 9 가 별칭 자체를 지우려면 먼저 여기가 0 이어야 한다.
void main() {
  const deprecated = [
    'darkBg',
    'darkSurface2',
    'darkSurface',
    'darkTextSub',
    'darkText',
    'darkDivider',
    'neonGreenDim',
    'neonGreen',
    'liveRed',
    'borderColor',
  ];

  test('lib/features 에 폐기 색 별칭이 없다', () {
    final bad = <String>[];
    for (final f
        in Directory('lib/features')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            // 피드 카드는 phase6 이전 코드로 되돌렸다 (2026-11-30). 글자
            // 11px 등 토큰을 따르지 않는 것이 의도된 상태라 여기서 뺀다.
            // 되돌리기를 취소하면 이 줄도 같이 지운다.
            .where((f) => !_feedLegacy(f.path))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final d in deprecated) {
          if (RegExp('AppColors\\.$d\\b').hasMatch(lines[i])) {
            bad.add('${f.path}:${i + 1} → $d');
          }
        }
      }
    }
    expect(
      bad,
      isEmpty,
      reason: '새 이름으로 바꾼다 (값은 동일하다):\n${bad.take(40).join("\n")}',
    );
  });

  // 폐기 글씨 별칭. 전부 새 토큰과 같은 값을 가리키므로 치환은
  // 화면을 바꾸지 않는다. Task 9 가 별칭을 지우려면 먼저 0 이어야 한다.
  //
  // 긴 이름을 앞에 둔다 — `caption` 이 `captionBold` 를 먹지 않게
  // \b 로 끊지만, 보고 메시지가 긴 쪽을 먼저 집도록 순서도 맞춘다.
  const deprecatedStyles = [
    'captionSmall',
    'captionBold',
    'caption',
    'bodySmall',
    'bodyBold',
    'heading1',
    'heading2',
    'heading3',
    'heading4',
    'badge',
  ];

  test('lib/features 에 폐기 글씨 별칭이 없다', () {
    final bad = <String>[];
    for (final f
        in Directory('lib/features')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            // 피드 카드는 phase6 이전 코드로 되돌렸다 (2026-11-30). 글자
            // 11px 등 토큰을 따르지 않는 것이 의도된 상태라 여기서 뺀다.
            // 되돌리기를 취소하면 이 줄도 같이 지운다.
            .where((f) => !_feedLegacy(f.path))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final d in deprecatedStyles) {
          if (RegExp('AppTextStyles\\.$d\\b').hasMatch(lines[i])) {
            bad.add('${f.path}:${i + 1} → $d');
          }
        }
      }
    }
    expect(
      bad,
      isEmpty,
      reason: '새 이름으로 바꾼다 (값은 동일하다):\n${bad.take(40).join("\n")}',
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
