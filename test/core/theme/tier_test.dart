import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/widgets/score_card.dart';

double _luminance(Color c) {
  double ch(int v) {
    final s = v / 255.0;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * ch((c.r * 255).round()) +
      0.7152 * ch((c.g * 255).round()) +
      0.0722 * ch((c.b * 255).round());
}

double _contrast(Color a, Color b) {
  final hi = math.max(_luminance(a), _luminance(b));
  final lo = math.min(_luminance(a), _luminance(b));
  return (hi + 0.05) / (lo + 0.05);
}

/// 0~360. 무채색이면 null.
///
/// 임계값 0.08 — 무채색에 가까운 두 티어가 이 아래에 있어야 한다:
/// `tierRookie #8A8A93`(채도 0.035)과 `tierSilver #B8BCC4`(0.047, 더 빠듯한 쪽).
/// 가장 낮은 유채색 티어 angler 는 0.345 라 여유가 크다.
double? _hue(Color c) {
  final r = c.r, g = c.g, b = c.b;
  final mx = math.max(r, math.max(g, b));
  final mn = math.min(r, math.min(g, b));
  if ((mx - mn) < 0.08) return null;
  final d = mx - mn;
  double h;
  if (mx == r) {
    h = ((g - b) / d) % 6;
  } else if (mx == g) {
    h = (b - r) / d + 2;
  } else {
    h = (r - g) / d + 4;
  }
  return (h * 60) % 360;
}

void main() {
  group('scoreTier — 경계와 이름은 변경 금지', () {
    test('점수 경계가 그대로다', () {
      expect(scoreTier(0).name, '루키');
      expect(scoreTier(299).name, '루키');
      expect(scoreTier(300).name, '앵글러');
      expect(scoreTier(799).name, '앵글러');
      expect(scoreTier(800).name, '프로');
      expect(scoreTier(1999).name, '프로');
      expect(scoreTier(2000).name, '다이아몬드');
      expect(scoreTier(4999).name, '다이아몬드');
      expect(scoreTier(5000).name, '마스터');
      expect(scoreTier(9999).name, '마스터');
      expect(scoreTier(10000).name, '그랜드마스터');
      expect(scoreTier(19999).name, '그랜드마스터');
      expect(scoreTier(20000).name, '레전드');
      expect(scoreTier(999999).name, '레전드');
    });

    test('next / prev 가 그대로다', () {
      expect(scoreTier(0).next, 300);
      expect(scoreTier(0).prev, 0);
      expect(scoreTier(1500).next, 2000);
      expect(scoreTier(1500).prev, 800);
      expect(scoreTier(20000).next, 20000);
      expect(scoreTier(20000).prev, 20000);
    });

    test('각 티어가 AppColors 의 티어 토큰을 쓴다', () {
      expect(scoreTier(0).color, AppColors.tierRookie);
      expect(scoreTier(300).color, AppColors.tierAngler);
      expect(scoreTier(800).color, AppColors.tierPro);
      expect(scoreTier(2000).color, AppColors.tierDiamond);
      expect(scoreTier(5000).color, AppColors.tierMaster);
      expect(scoreTier(10000).color, AppColors.tierGrandmaster);
      expect(scoreTier(20000).color, AppColors.tierLegend);
    });
  });

  group('티어 색 — Material 2014 팔레트를 쓰지 않는다', () {
    test('tierColors 는 낮은 티어부터 7개다', () {
      expect(AppColors.tierColors.length, 7);
      expect(AppColors.tierColors.first, AppColors.tierRookie);
      expect(AppColors.tierColors.last, AppColors.tierLegend);
    });

    test('Material 500 팔레트 색이 하나도 없다', () {
      const banned = [
        Color(0xFF9E9E9E), // Grey 500
        Color(0xFF4CAF50), // Green 500
        Color(0xFF2196F3), // Blue 500
        Color(0xFF00BCD4), // Cyan 500
        Color(0xFF9C27B0), // Purple 500
        Color(0xFFE91E63), // Pink 500
        Color(0xFFFFD700), // 구 gold
      ];
      for (final c in AppColors.tierColors) {
        expect(banned, isNot(contains(c)), reason: '$c 는 Material 2014 팔레트다');
      }
    });

    test('7색이 서로 다르다', () {
      expect(AppColors.tierColors.toSet().length, 7);
    });

    test('모두 bg 위에서 3:1 이상 — 그래픽 요소 최소 대비', () {
      for (final c in AppColors.tierColors) {
        expect(_contrast(c, AppColors.bg), greaterThanOrEqualTo(3.0));
      }
    });

    test('accent 와 색상이 겹치지 않는다 — 브랜드색과 티어가 혼동되면 안 된다', () {
      final accentHue = _hue(AppColors.accent)!;
      for (final c in AppColors.tierColors) {
        final h = _hue(c);
        if (h == null) continue; // 루키는 무채색
        final d = (h - accentHue).abs();
        final dist = math.min(d, 360 - d);
        expect(dist, greaterThan(40.0), reason: '$c 의 hue 가 accent 와 $dist 밖에 안 떨어졌다');
      }
    });

    test('루키만 무채색이고 나머지는 유채색이다', () {
      expect(_hue(AppColors.tierRookie), isNull);
      for (final c in AppColors.tierColors.skip(1)) {
        expect(_hue(c), isNotNull);
      }
    });
  });

  group('메달 색 — 채도를 낮춘다', () {
    test('구 값을 쓰지 않는다', () {
      expect(AppColors.gold, isNot(const Color(0xFFFFD700)));
      expect(AppColors.silver, isNot(const Color(0xFFB0BEC5)));
      expect(AppColors.bronze, isNot(const Color(0xFFCD7F32)));
    });

    test('셋 다 bg 위에서 3:1 이상 — 그래픽 요소 최소 대비', () {
      expect(_contrast(AppColors.gold, AppColors.bg), greaterThanOrEqualTo(3.0));
      expect(_contrast(AppColors.silver, AppColors.bg), greaterThanOrEqualTo(3.0));
      expect(_contrast(AppColors.bronze, AppColors.bg), greaterThanOrEqualTo(3.0));
    });

    test('금·동은 따뜻한 유채색이고 은은 무채색 — 셋이 구분되는 실제 근거', () {
      // 금(L 0.505)과 은(L 0.501)은 명도가 0.8% 차이라 명도로는 구분되지
      // 않는다. 셋을 구분하는 것은 "금·동은 따뜻한 색, 은은 회색"이라는
      // 색상 차이다. 명도 순서를 주장하는 테스트는 값이 조금만 바뀌어도
      // 뒤집히므로 쓰지 않는다.
      expect(_hue(AppColors.gold), isNotNull, reason: '금은 유채색이어야 한다');
      expect(_hue(AppColors.bronze), isNotNull, reason: '동은 유채색이어야 한다');
      expect(_hue(AppColors.silver), isNull, reason: '은은 무채색이어야 한다');

      // 따뜻한 영역(0~60도)에 있어야 금속 느낌이 난다.
      expect(_hue(AppColors.gold)!, lessThan(60.0));
      expect(_hue(AppColors.bronze)!, lessThan(60.0));
    });

    test('금과 동은 휘도가 1.5배 이상 차이난다 — 1·3위가 섞이지 않는다', () {
      expect(_luminance(AppColors.gold) / _luminance(AppColors.bronze),
          greaterThanOrEqualTo(1.5));
    });

    test('레전드 티어는 금색과 같다', () {
      expect(AppColors.tierLegend, AppColors.gold);
    });
  });
}
