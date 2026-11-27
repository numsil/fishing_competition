import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_radius.dart';
import 'package:fishing_competition/core/theme/app_icon_size.dart';

void main() {
  group('Radius — 19종을 6종으로', () {
    test('all 은 6개다', () {
      expect(AppRadius.all.length, 6);
    });

    test('허용된 값만 쓴다', () {
      expect(AppRadius.all, [6.0, 10.0, 14.0, 18.0, 28.0, 9999.0]);
    });

    test('작은 것부터 커진다', () {
      for (var i = 1; i < AppRadius.all.length; i++) {
        expect(AppRadius.all[i], greaterThan(AppRadius.all[i - 1]));
      }
    });

    test('BorderRadius 헬퍼가 토큰 값과 일치한다', () {
      expect(AppRadius.brXs.topLeft.x, AppRadius.xs);
      expect(AppRadius.brSm.topLeft.x, AppRadius.sm);
      expect(AppRadius.brMd.topLeft.x, AppRadius.md);
      expect(AppRadius.brLg.topLeft.x, AppRadius.lg);
      expect(AppRadius.brXl.topLeft.x, AppRadius.xl);
      expect(AppRadius.brPill.topLeft.x, AppRadius.pill);
    });

    test('brTopXl 은 위만 둥글다 — 바텀시트', () {
      expect(AppRadius.brTopXl.topLeft.x, AppRadius.xl);
      expect(AppRadius.brTopXl.bottomLeft.x, 0);
    });

    test('xs 는 작은 요소 전용이라 sm 보다 작다 — 작은 배지가 알약이 되지 않게', () {
      expect(AppRadius.xs, lessThan(AppRadius.sm));
      expect(AppRadius.xs, 6.0);
    });

    test('버튼 3사이즈가 쓸 radius 가 모두 토큰에 있다', () {
      // lg 48 / md 40 → md(14), sm 32 → sm(10)
      expect(AppRadius.all, contains(14.0));
      expect(AppRadius.all, contains(10.0));
    });
  });

  group('아이콘 크기 — 16종을 4종(+hero)으로', () {
    test('all 은 4개다 — hero 는 EmptyState 전용이라 제외', () {
      expect(AppIconSize.all.length, 4);
      expect(AppIconSize.all, [12.0, 16.0, 20.0, 24.0]);
    });

    test('4px 간격 — 광학 크기가 구분된다', () {
      expect(AppIconSize.sm - AppIconSize.xs, 4.0);
      expect(AppIconSize.md - AppIconSize.sm, 4.0);
      expect(AppIconSize.lg - AppIconSize.md, 4.0);
    });

    test('xs 는 메타 행 전용이라 bodySm(13) 보다 작다', () {
      // 글자보다 아이콘이 크면 행이 아이콘 줄처럼 보인다.
      expect(AppIconSize.xs, lessThan(13.0));
      expect(AppIconSize.xs, 12.0);
    });

    test('hero 는 all 에 없다', () {
      expect(AppIconSize.all, isNot(contains(AppIconSize.hero)));
      expect(AppIconSize.hero, 48.0);
    });

    test('stroke 가 1.6 으로 통일됐다', () {
      expect(AppIconSize.stroke, 1.6);
    });

    test('아이콘이 최소 히트영역 44 를 넘지 않는다 — 버튼이 아이콘을 감싼다', () {
      for (final s in AppIconSize.all) {
        expect(s, lessThan(44.0));
      }
    });
  });
}
