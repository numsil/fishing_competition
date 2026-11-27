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

void main() {
  test('lib/features 의 AppButton 은 장식 아이콘을 받지 않는다', () {
    final found = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].contains('AppButton(')) continue;
        // 한 호출부 안(최대 14줄)에서 icon: 인자를 찾는다.
        final end = (i + 14).clamp(0, lines.length);
        for (var j = i + 1; j < end; j++) {
          if (RegExp(r'^\s*icon:\s*LucideIcons\.\w+,\s*$').hasMatch(lines[j])) {
            found.add('${f.path}:${j + 1} → ${lines[j].trim()}');
            break;
          }
        }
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
