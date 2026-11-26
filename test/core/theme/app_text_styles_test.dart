import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';

void main() {
  group('7단 스케일 — 18종을 7종으로 줄인다', () {
    test('scale 은 7개다', () {
      expect(AppTextStyles.scale.length, 7);
    });

    test('fontSize 가 큰 것부터 엄격히 작아진다 — 같은 크기가 둘 있으면 위계가 없다', () {
      final sizes = AppTextStyles.scale.map((s) => s.fontSize!).toList();
      for (var i = 1; i < sizes.length; i++) {
        expect(sizes[i], lessThan(sizes[i - 1]),
            reason: '$i 번째 ${sizes[i]} 가 앞의 ${sizes[i - 1]} 보다 작지 않다');
      }
    });

    test('허용된 7개 값만 쓴다', () {
      expect(AppTextStyles.scale.map((s) => s.fontSize).toList(),
          [40.0, 28.0, 20.0, 17.0, 15.0, 13.0, 10.0]);
    });

    test('모든 인접 쌍이 최소 2px 차이 — 1px 차이는 위계를 만들지 못한다', () {
      final sizes = AppTextStyles.scale.map((s) => s.fontSize!).toList();
      for (var i = 1; i < sizes.length; i++) {
        expect(sizes[i - 1] - sizes[i], greaterThanOrEqualTo(2.0),
            reason: '${sizes[i - 1]} 와 ${sizes[i]} 가 2px 미만 차이다');
      }
    });

    test('12px 이 없다 — 13px(147건)과 1px 차이라 폐기했다', () {
      expect(AppTextStyles.scale.map((s) => s.fontSize), isNot(contains(12.0)));
    });
  });

  group('Weight — Pretendard 는 w700 에서 충분히 무겁다', () {
    test('w800 / w900 을 쓰지 않는다', () {
      for (final s in AppTextStyles.scale) {
        expect(s.fontWeight!.value, lessThanOrEqualTo(FontWeight.w700.value),
            reason: '${s.fontSize}px 가 ${s.fontWeight} 다');
      }
    });

    test('제목은 w600 이상, 본문은 w500 이다', () {
      expect(AppTextStyles.display.fontWeight, FontWeight.w700);
      expect(AppTextStyles.h1.fontWeight, FontWeight.w700);
      expect(AppTextStyles.h2.fontWeight, FontWeight.w700);
      expect(AppTextStyles.h3.fontWeight, FontWeight.w600);
      expect(AppTextStyles.body.fontWeight, FontWeight.w500);
      expect(AppTextStyles.bodySm.fontWeight, FontWeight.w500);
    });
  });

  group('letter-spacing — 큰 글자는 좁히고 마이크로 라벨은 0', () {
    test('28px 이상은 음수 트래킹', () {
      expect(AppTextStyles.display.letterSpacing, lessThan(0));
      expect(AppTextStyles.h1.letterSpacing, lessThan(0));
    });

    test('label 의 자간은 0 이다 — 한글 라벨이 흩어지지 않게', () {
      // 0.9 로 되돌리면 호출부 4곳이 다시 .copyWith(letterSpacing: 0) 으로
      // 취소해야 한다. 그 반복이 이 토큰을 고치게 만든 이유다.
      expect(AppTextStyles.label.letterSpacing, isNull);
      expect(AppTextStyles.label.fontWeight, FontWeight.w700);
    });
  });

  group('색을 담지 않는다 — 색은 Theme 또는 호출부가 정한다', () {
    test('scale 의 모든 스타일에 color 가 없다', () {
      for (final s in AppTextStyles.scale) {
        expect(s.color, isNull, reason: '${s.fontSize}px 에 색이 박혀 있다');
      }
    });
  });

  group('폐기 토큰 — 이름은 남기고 새 스케일을 가리킨다', () {
    test('제목 토큰이 w800 을 벗어난다', () {
      for (final s in [
        AppTextStyles.heading1,
        AppTextStyles.heading2,
        AppTextStyles.heading3,
        AppTextStyles.heading4,
      ]) {
        expect(s.fontWeight!.value, lessThanOrEqualTo(FontWeight.w700.value));
      }
    });

    test('heading1~4 는 각각 h2/h3/h3/bodyBold 를 가리킨다 — 강조(굵기)를 잃지 않는다', () {
      expect(AppTextStyles.heading1, AppTextStyles.h2);
      expect(AppTextStyles.heading2, AppTextStyles.h3);
      expect(AppTextStyles.heading3, AppTextStyles.h3);
      // 구 heading4 는 15/w800 이었다. body(w500)를 가리키면 본문과 구분이 안 된다.
      expect(AppTextStyles.heading4, AppTextStyles.bodyBold);
      expect(AppTextStyles.heading4.fontWeight, FontWeight.w700);
    });

    test('body 가 15px 로 상향됐다 — spec 4.2 의 14→15', () {
      expect(AppTextStyles.body.fontSize, 15.0);
    });

    test('bodySmall 이 bodySm 을 가리킨다', () {
      expect(AppTextStyles.bodySmall, AppTextStyles.bodySm);
    });

    test('badge 가 label 을 가리킨다', () {
      expect(AppTextStyles.badge, AppTextStyles.label);
    });

    test('caption 이 bodySm(13) 을 가리킨다 — 12px 폐기에 따른 상향', () {
      expect(AppTextStyles.caption, AppTextStyles.bodySm);
      expect(AppTextStyles.caption.fontSize, 13.0);
    });

    test('captionSmall 이 label(10) 을 가리킨다 — 기존 11px', () {
      expect(AppTextStyles.captionSmall, AppTextStyles.label);
    });

    test('폐기 토큰에도 12px 이 없다', () {
      for (final s in [
        AppTextStyles.caption,
        AppTextStyles.captionBold,
        AppTextStyles.captionSmall,
        AppTextStyles.badge,
      ]) {
        expect(s.fontSize, isNot(12.0));
      }
    });
  });

  group('fontFamily', () {
    test('Pretendard 다', () {
      expect(AppTextStyles.fontFamily, 'Pretendard');
    });
  });
}
