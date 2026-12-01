import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 티어 테두리가 "끊겨" 보이지 않게 색띠를 지킨다.
///
/// 예전 팔레트는 양 끝이 `#1A0028` 같은 거의 검정이었다. 어두운 배경 위에서
/// 그 띠가 지나가는 동안 테두리가 사라져, 빙글빙글 도는 고리가 한 바퀴마다
/// 멈추는 것처럼 보였다. 색은 디자인 취향이라 값을 고정하지 않고, 끊겨
/// 보이게 만드는 두 가지만 막는다.
void main() {
  _seamGuard();

  final src = File('lib/core/widgets/tier_avatar.dart').readAsStringSync();

  List<int> palette(String name) {
    final m = RegExp('const $name = \\[(.*?)\\];', dotAll: true).firstMatch(src);
    expect(m, isNotNull, reason: '$name 을 찾지 못했다 — 이름이 바뀌었나?');
    return RegExp(r'0x([0-9A-Fa-f]{8})')
        .allMatches(m!.group(1)!)
        .map((c) => int.parse(c.group(1)!, radix: 16))
        .toList();
  }

  /// 가장 밝은 채널. 검정에 가까운지 보는 데는 이걸로 충분하다.
  int brightest(int argb) {
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    return [r, g, b].reduce((a, c) => a > c ? a : c);
  }

  /// 눈이 느끼는 밝기. 어디가 '반짝이는 지점' 인지는 이걸로 판단한다 —
  /// 채널 최대값으로 보면 주황(FF6D00)과 금색(FFD54F)이 둘 다 0xFF 라
  /// 구분되지 않는다.
  double luma(int argb) {
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  for (final name in ['_masterColors', '_gmColors', '_legendColors']) {
    group(name, () {
      test('검정에 가까운 색이 없다 — 그 구간에서 테두리가 사라진다', () {
        final dark = palette(name).where((c) => brightest(c) < 0x60).toList();
        expect(dark, isEmpty,
            reason: '가장 밝은 채널이 0x60 미만인 색: '
                '${dark.map((c) => c.toRadixString(16)).join(", ")}');
      });

      test('첫 색과 끝 색이 같다 — 이어붙인 자리에 금이 보이면 안 된다', () {
        final p = palette(name);
        expect(p.first, p.last);
      });

      test('밝은 지점이 둘이다 — 하나면 반 바퀴가 어두워 회전이 띄엄띄엄하다', () {
        final p = palette(name).map(luma).toList();
        // 양 끝은 같은 값이므로 마지막 하나를 빼고 극대점을 센다.
        final ring = p.sublist(0, p.length - 1);
        var peaks = 0;
        for (var i = 0; i < ring.length; i++) {
          final prev = ring[(i - 1 + ring.length) % ring.length];
          final next = ring[(i + 1) % ring.length];
          if (ring[i] > prev && ring[i] > next) peaks++;
        }
        expect(peaks, 2);
      });
    });
  }
}

/// 돌아가는 색띠에 '잘린 선' 이 생기지 않게 막는다.
///
/// `SweepGradient` 의 각도는 0~2π 로 계산된다. `startAngle` 을 옮기면 한
/// 바퀴를 벗어나는 구간이 생기고, 그 구간은 끝 색으로 뭉개진다(clamp).
/// 예전에는 -π/2 ~ 3π/2 로 돌려놔서 사분면 하나가 통째로 단색이 됐고,
/// 그 경계가 그라데이션이 잘린 선으로 보였다. 시작 위치는
/// `GradientRotation` 으로 옮긴다.
void _seamGuard() {
  test('SweepGradient 에 startAngle / endAngle 을 쓰지 않는다', () {
    // 주석은 뺀다 — 이 금지 사항을 설명하는 주석이 그 안에 있다.
    final src = File('lib/core/widgets/tier_avatar.dart')
        .readAsLinesSync()
        .where((l) => !l.trimLeft().startsWith('//'))
        .join('\n');
    expect(src.contains('startAngle'), isFalse,
        reason: '사분면이 단색으로 뭉개져 고리가 잘려 보인다. '
            '시작 위치는 GradientRotation 으로 옮길 것');
    expect(src.contains('endAngle'), isFalse);
  });
}
