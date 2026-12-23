import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — 테두리와 구분선.
///
/// 테두리는 기본적으로 지우고 배경을 한 단계 올려 경계를 만든다
/// (spec §5 — 틴트 배경 + 테두리 + 글자는 세 겹이다). 73곳 중 51곳을
/// 지웠다. 남은 22곳은 **배경을 올릴 수 없는 자리**다:
///   · 색 요소를 배경에서 떼어내는 고리(순위 메달·아바타 점·선택 번호) 8곳
///   · 이미지 위의 선택/대표 표시 12곳 — 사진 위엔 면을 올릴 수 없다
///   · 팀 색 스와치의 선택 표시 1곳
///   · 포디움 카드의 금·은·동 테두리 1곳 — 선이 곧 등수다
///   · 다이얼로그 입력 필드의 "수정됨" 표시 1곳
/// 늘어나면 테스트가 잡는다.
///
/// **2026-12-15** — 조과 입력 화면 정리로 사진 둘레 강조 테두리 2곳(리그·개인
/// 한 장 입력)을 지웠다.
const borderRatchet = 21;

void main() {
  test('Border.all 이 선언된 수와 정확히 같다', () {
    var n = 0;
    final where = <String>[];
    for (final f in _dartFiles()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (lines[i].contains('Border.all(')) {
          n++;
          where.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(n, borderRatchet,
        reason: '배경을 올려 경계를 만든다:\n${where.join("\n")}');
  });

  test('Divider 가 색·두께를 직접 지정하지 않는다', () {
    // app_theme.dart 의 dividerTheme 이 surface3 / 1px 를 준다.
    // 호출부가 색을 다시 쓰면 테마를 바꿔도 안 따라온다.
    final bad = <String>[];
    for (final f in _dartFiles()) {
      final src = f.readAsStringSync();
      for (final m in RegExp(r'\bDivider\(([^)]*)\)').allMatches(src)) {
        final args = m.group(1)!;
        if (args.contains('color:') || args.contains('thickness:')) {
          final line = src.substring(0, m.start).split('\n').length;
          bad.add('${f.path}:$line → ${args.trim()}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'color/thickness 를 지우고 테마에 맡긴다:\n${bad.join("\n")}');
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
