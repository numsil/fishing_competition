import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 3 에서 AppAppBar 로 바꾼 화면들이 규칙을 지키는지 소스에서 확인한다.
///
/// 화면을 실제로 띄우려면 Supabase·Riverpod provider 를 전부 세워야 해서
/// 정적 검사로 대신한다. 위젯 동작 자체는 app_app_bar_test.dart 가 본다.
void main() {
  late List<File> screens;

  setUpAll(() {
    screens = Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(screens, isNotEmpty, reason: 'lib/features 를 못 읽었다');
  });

  test('AppAppBar 를 쓰는 파일에 뒤로가기 leading 이 남아 있지 않다', () {
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      if (!s.contains('AppAppBar(')) continue;
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end - 1);
        if (blk.contains('leading:')) {
          bad.add('${f.path}:${_lineOf(s, m.start)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'AppAppBar 는 leading 을 받지 않는다. '
            'leadingIcon 을 쓰거나 줄을 지워야 한다:\n${bad.join("\n")}');
  });

  test('AppAppBar 블록에 고정값 인자를 넘기지 않는다', () {
    const forbidden = [
      'centerTitle',
      'elevation',
      'backgroundColor',
      'foregroundColor',
      'surfaceTintColor',
      'titleTextStyle',
      'automaticallyImplyLeading',
      'scrolledUnderElevation',
    ];
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end - 1);
        for (final k in forbidden) {
          if (blk.contains('$k:')) {
            bad.add('${f.path}:${_lineOf(s, m.start)} → $k');
          }
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'AppAppBar 가 고정값을 쓴다. 이 인자들은 지운다:\n${bad.join("\n")}');
  });

  test('title 에 Text 위젯을 넘기지 않는다 — 문자열이거나 titleWidget 이다', () {
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end - 1);
        if (RegExp(r'title:\s*(const\s+)?Text\(').hasMatch(blk)) {
          bad.add('${f.path}:${_lineOf(s, m.start)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'title 은 String 이다. 위젯이면 titleWidget 을 쓴다:\n${bad.join("\n")}');
  });

  test('AppAppBar 블록에 Material Icons 를 쓰지 않는다 — lucide_icons 만', () {
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end - 1);
        if (RegExp(r'\bIcons\.').hasMatch(blk)) {
          bad.add('${f.path}:${_lineOf(s, m.start)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'AppAppBar 안에서는 LucideIcons 를 쓴다:\n${bad.join("\n")}');
  });

  test('AppAppBar.actions 안에 raw IconButton 이 없다', () {
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end - 1);
        if (RegExp(r'actions:\s*\[').hasMatch(blk) &&
            RegExp(r'(?<!App)IconButton\(').hasMatch(blk)) {
          bad.add('${f.path}:${_lineOf(s, m.start)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'actions 는 AppIconButton 을 쓴다:\n${bad.join("\n")}');
  });

  test('AppAppBar.actions 끝에 수동 여백을 넣지 않는다', () {
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end - 1);
        if (RegExp(r'actions:\s*\[').firstMatch(blk) == null) continue;
        if (RegExp(r'SizedBox\(\s*width:[^)]*\)\s*,?\s*\]').hasMatch(blk)) {
          bad.add('${f.path}:${_lineOf(s, m.start)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'AppAppBar 가 우측 여백을 붙인다. actions 끝의 SizedBox 를 '
            '지운다:\n${bad.join("\n")}');
  });
}

/// `open` 위치의 여는 괄호부터 짝이 맞는 닫는 괄호까지 잘라낸다.
String _block(String s, int open) {
  var depth = 0;
  for (var j = open; j < s.length; j++) {
    if (s[j] == '(') depth++;
    if (s[j] == ')') {
      depth--;
      if (depth == 0) return s.substring(open, j + 1);
    }
  }
  return s.substring(open);
}

int _lineOf(String s, int index) =>
    '\n'.allMatches(s.substring(0, index)).length + 1;
