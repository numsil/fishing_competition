import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// 아이콘 크기를 토큰 4종으로 묶어 둔다.
///
/// 한 리스트의 메타 행은 12, 옆 리스트는 10, 그 아래는 13 이면 같은 종류의
/// 행인데 서로 달라 보인다. 실제로 lib/features 에 10·11·12·13·16·18·20 이
/// 51곳에 흩어져 있었고, 전부 토큰으로 모았다.
///
/// 남은 숫자는 빈 상태·플레이스홀더 일러스트(28~64)다. 이것들은 화면에
/// 하나씩만 나와 서로 겹쳐 보이지 않으므로 통일 이득이 적고, 28 을 48 로
/// 올리면 레이아웃이 밀린다. 그래서 값은 두고 **수만 묶는다** — 조용히
/// 늘지 못하게.
///
/// 새 아이콘은 AppIconSize 토큰을 쓴다. 이 숫자를 올릴 일은
/// 일러스트가 새로 생길 때뿐이고, 그때는 그 줄에 이유를 주석으로 남긴다.
const _byArea = <String, int>{
  'dm': 1,
  'feed': 7,
  'league': 10,
  'marketplace': 1,
  'my_league': 6,
  'notifications': 1,
  'profile': 6,
  'upload': 5,
};

void main() {
  test('영역별 아이콘 크기 숫자가 선언된 수와 정확히 같다', () {
    final actual = <String, int>{};
    final detail = <String, List<String>>{};

    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        // 피드 카드는 phase6 이전 코드로 되돌렸다 (2026-11-30). 글자
        // 11px 등 토큰을 따르지 않는 것이 의도된 상태라 여기서 뺀다.
        // 되돌리기를 취소하면 이 줄도 같이 지운다.
        .where((f) => !_feedLegacy(f.path))) {
      if (f.path.contains('.freezed.') || f.path.endsWith('.g.dart')) continue;
      final area = f.path.split('/')[2];
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        // Icon 의 인자인지 본다 — SizedBox 등의 size: 와 섞이지 않게.
        final ctx = lines.sublist((i - 3).clamp(0, i), i + 1).join('\n');
        if (!ctx.contains('Icon(') && !ctx.contains('icon:')) continue;
        for (final _ in RegExp(r'\bsize:\s*[0-9]').allMatches(lines[i])) {
          actual[area] = (actual[area] ?? 0) + 1;
          (detail[area] ??= []).add('${f.path}:${i + 1} → ${lines[i].trim()}');
        }
      }
    }

    final drift = <String>[];
    for (final area in {..._byArea.keys, ...actual.keys}) {
      final want = _byArea[area] ?? 0;
      final got = actual[area] ?? 0;
      if (want != got) {
        drift.add('$area: 선언 $want, 실제 $got'
            '${got == 0 ? " — 래칫에서 지운다" : ""}');
      }
    }

    expect(
      drift,
      isEmpty,
      reason: 'AppIconSize 토큰을 쓴다 (xs 12 · sm 16 · md 20 · lg 24 · '
          'hero 48). 일러스트라 토큰이 안 맞으면 그 줄에 이유를 주석으로\n'
          '남기고 래칫을 올린다:\n${drift.join("\n")}\n\n'
          '${drift.map((d) => detail[d.split(":")[0]]?.join("\n") ?? "").join("\n")}',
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
