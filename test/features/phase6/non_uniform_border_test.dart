import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// 색이 다른 변을 가진 `Border(` 와 `borderRadius` 를 같이 쓰면
/// Flutter 의 `paint()` 가 어서션으로 터진다
/// ("A borderRadius can only be given on borders with uniform colors").
///
/// 터지면 그 위젯의 **자식이 통째로 안 그려진다.** 랭킹 포디움이 정확히
/// 그랬다 — 바 안의 "N위" 글자가 보이지 않았고, 아무도 실기기에서 열어
/// 보지 않아 몰랐다 (2026-11-27 발견).
///
/// 소스를 읽어 같은 조합이 다시 생기는지 본다. 위젯 테스트로는 화면마다
/// 펌프해야 잡히는데, 이 조합은 쓰이는 분기에서만 터져서 커버리지에
/// 의존하게 된다.
void main() {
  test('BoxDecoration 에 borderRadius 와 변별 Border 를 같이 쓰지 않는다', () {
    final bad = <String>[];
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      for (final m in RegExp(r'BoxDecoration\(').allMatches(src)) {
        final body = _balanced(src, src.indexOf('(', m.start));
        if (body == null) continue;
        if (!body.contains('borderRadius')) continue;
        // `Border(` 는 변별 생성자다. `Border.all(` 은 균일하므로 안전하다.
        if (!RegExp(r'(?<![A-Za-z.])Border\(').hasMatch(body)) continue;
        final line = src.substring(0, m.start).split('\n').length;
        bad.add('${f.path}:$line');
      }
    }
    expect(bad, isEmpty,
        reason: 'paint() 가 터져 자식이 안 그려진다. 테두리를 지우고 면 '
            '단계로 구분하거나, 모든 변의 색을 같게 한다:\n${bad.join("\n")}');
  });
}

/// [open] 의 여는 괄호에 대응하는 닫는 괄호까지의 내용. 문자열 리터럴 안의
/// 괄호는 세지 않는다.
String? _balanced(String s, int open) {
  var depth = 0;
  for (var i = open; i < s.length; i++) {
    final c = s[i];
    if (c == '(') {
      depth++;
    } else if (c == ')') {
      depth--;
      if (depth == 0) return s.substring(open + 1, i);
    } else if (c == '"' || c == "'") {
      final q = c;
      i++;
      while (i < s.length && s[i] != q) {
        if (s[i] == r'\') i++;
        i++;
      }
    }
  }
  return null;
}
