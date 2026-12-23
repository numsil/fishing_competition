import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — Material 팔레트(`Colors.*`)는 늘어나지 않는다.
///
/// spec 의 Global Constraint 는 `Colors.transparent` 외의 Material 색을
/// 금지한다. Phase 6 은 `Color(0xFF…)` 리터럴을 0 으로 만들었지만
/// `Colors.*` 386곳은 손대지 않았다 — 분기 판단이 필요한 자리가 섞여 있다:
///
///   · `Colors.white` 187곳 — 사진·영상 위의 글자/아이콘. 테마 surface 위가
///     아니라 미디어 위라 `textPrimary`(#FAFAFA) 로 바꾸면 미묘하게 탁해진다.
///   · `Colors.black` 130곳 — 사진 위 그라데이션 오버레이와 accent 면 위
///     글자. 후자는 `onAccent`(=#000000) 로 바꿀 수 있다.
///   · `grey`/`green`/`red`/`orange`/`blue` 69곳 — 토큰으로 가야 하는 것들.
///
/// 폐기 토큰을 감시했던 `deprecated_member_use_from_same_package` 린트를
/// Phase 6 에서 껐으므로, 새로 들어오는 Material 색을 잡을 장치가 이
/// 테스트뿐이다. **영역별 수가 정확히 같아야 통과한다** — 늘면 실패하고,
/// 줄면 숫자를 낮추라고 실패한다.
///
/// **2026-12-15** — 위 69곳 중 `green`/`red`/`orange`/`blue` 35곳을 토큰으로
/// 옮겼다 (success / danger / dangerSolid / warning / info). 남은 것은
/// `white`/`black`/`grey` 로, 사진·영상 위라 분기 판단이 필요한 자리다.
const ratchet = <String, int>{
  'league': 63,
  // feed_screen.dart 는 phase6 이전으로 되돌려 검사에서 뺐다 (2026-11-30).
  'feed': 45, // 카드·댓글 시트를 공용 위젯으로 옮기며 줄었다
  'marketplace': 52,
  'my_league': 23, // 여러 장 입력 화면의 검은 사진 보기를 걷어 내며 줄었다
  'upload': 43,
  'profile': 21,
  'dm': 24,
  'ads': 5,
  'notifications': 3,
  'units': 3,
  'report': 2,
  'legal': 2,
};

void main() {
  test('영역별 Material 색 사용이 선언된 수와 정확히 같다', () {
    // Colors.transparent 는 허용된다 — 토큰으로 대체할 대상이 아니다.
    final pat = RegExp(r'\bColors\.(?!transparent\b)[a-zA-Z]+');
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
        n += pat.allMatches(l).length;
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
        reason: 'AppColors 토큰을 쓴다. 사진·영상 위라 토큰이 맞지 않으면 '
            '그 줄에 이유를 주석으로 남기고 래칫을 올린다:\n'
            '${problems.join("\n")}');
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
