import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// 세로로 놓인 주요 버튼은 화면 폭을 꽉 채운다.
///
/// `AppButton` 의 기본값은 `fullWidth: false` 다. 줄 안에 들어가는 작은
/// 버튼(거절·수락처럼 한 줄에 둘)이 더 흔해서 그렇게 정했는데, 화면 하단에
/// 홀로 놓이는 주요 버튼에서 이 값을 빼먹으면 글자 폭만큼만 그려진다.
/// 「팀 관리」·「유저 초대」·「조과 등록하기」가 전부 그렇게 작게 나왔다.
/// 위아래로 전체폭 요소가 있는 자리에서는 눌러야 할 것이 작아 보이고,
/// 화면마다 크기가 달라 통일감도 깨진다.
///
/// 정답을 코드가 알 방법은 없다 — Row 안인지 Column 안인지는 호출부 문맥에
/// 달렸다. 그래서 **수만 묶는다**: `fullWidth` 를 적지 않은 호출이 지금보다
/// 늘지 못하게 한다. 새 버튼을 만들 때 한 번 생각하고 쓰라는 뜻이다.
///
/// 아래 숫자를 올려야 한다면, 그 호출이 정말 줄 안에 들어가는 버튼인지
/// 먼저 본다. 맞다면 그 줄에 이유를 주석으로 남기고 올린다.
const _byArea = <String, int>{
  'follow': 1, // 팔로우/언팔로우 — 리스트 행 오른쪽
  'league': 6, // 거절·수락 쌍, 시트 안 작은 버튼, stretch Column 안
  'my_league': 2, // 앨범 공유 바, 조과 등록 행
  'upload': 1, // 상단 액션
};

void main() {
  test('fullWidth 를 적지 않은 AppButton 이 선언된 수와 정확히 같다', () {
    final actual = <String, int>{};
    final detail = <String, List<String>>{};

    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      if (f.path.contains('.freezed.') || f.path.endsWith('.g.dart')) continue;
      final area = f.path.split('/')[2];
      final src = f.readAsStringSync();

      for (final m in RegExp(r'(?<![A-Za-z])AppButton\(').allMatches(src)) {
        // 괄호 균형으로 호출 한 덩어리를 떼어 낸다.
        var i = m.end;
        var depth = 1;
        while (i < src.length && depth > 0) {
          if (src[i] == '(') depth++;
          if (src[i] == ')') depth--;
          i++;
        }
        final call = src.substring(m.start, i);
        if (call.contains('fullWidth')) continue;

        actual[area] = (actual[area] ?? 0) + 1;
        final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
        (detail[area] ??= []).add('${f.path}:$line');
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
      reason: '화면에 홀로 놓이는 버튼이면 fullWidth: true 를 준다. 줄 안에 '
          '들어가는 버튼이면 fullWidth: false 를 명시하고 래칫을 올린다:\n'
          '${drift.join("\n")}\n\n'
          '${drift.map((d) => detail[d.split(":")[0]]?.join("\n") ?? "").join("\n")}',
    );
  });
}
