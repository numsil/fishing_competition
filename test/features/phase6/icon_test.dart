import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — Material Icons 를 lucide 로 통일한다.
///
/// 두 세트는 선 굵기와 모서리 처리가 달라 섞이면 한눈에 조잡해 보인다.
void main() {
  test('lib/features 에 Material Icons 가 없다', () {
    final bad = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        if (l.trimLeft().startsWith('//')) continue;
        // `LucideIcons.` 의 'Icons.' 부분이 걸리지 않도록 앞 글자를 막는다.
        for (final m in RegExp(r'(?<![A-Za-z])Icons\.([a-zA-Z_]+)').allMatches(l)) {
          bad.add('${f.path}:${i + 1} → ${m.group(0)}');
        }
      }
    }
    expect(bad, isEmpty, reason: 'lucide 로 바꾼다:\n${bad.take(40).join("\n")}');
  });
}
