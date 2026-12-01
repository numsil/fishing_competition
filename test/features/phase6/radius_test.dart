import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// 모서리 반경을 토큰 6종으로 묶어 둔다.
///
/// 한 화면 안에서 카드는 14, 그 안의 칩은 7, 옆 버튼은 20 이면 아무것도
/// 맞아 보이지 않는다. 실제로 lib/features 에 18종(2·3·4·5·6·7·8·9·10·
/// 11·12·13·14·15·16·18·20·22·999)이 212곳에 흩어져 있었다.
///
/// 래칫은 0 이다. 사진 위 오버레이처럼 토큰이 안 맞는 자리가 생기면
/// 그 줄에 이유를 주석으로 남기고 이 숫자를 올린다.
const _allowed = 0;

void main() {
  test('lib/features 에 반경 숫자가 없다 — 반경은 AppRadius 가 정한다', () {
    // `BorderRadius.zero` 는 숫자가 아니므로 걸리지 않는다 (의도적 각짐).
    final literal = RegExp(r'(?:Border)?Radius\.circular\(\s*-?[0-9.]');
    final found = <String>[];

    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        // 피드 카드는 phase6 이전 코드로 되돌렸다 (2026-11-30). 글자
        // 11px 등 토큰을 따르지 않는 것이 의도된 상태라 여기서 뺀다.
        // 되돌리기를 취소하면 이 줄도 같이 지운다.
        .where((f) => !_feedLegacy(f.path))) {
      if (f.path.contains('.freezed.') || f.path.endsWith('.g.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (literal.hasMatch(lines[i])) {
          found.add('${f.path}:${i + 1} → ${lines[i].trim()}');
        }
      }
    }

    expect(
      found.length,
      _allowed,
      reason: 'AppRadius 토큰을 쓸 것 (xs 6 · sm 10 · md 14 · lg 18 · '
          'xl 28 · pill):\n${found.join("\n")}',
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
