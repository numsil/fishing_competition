import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/utils/overlay_panel_height.dart';

/// 검색칸 아래 목록이 키보드에 가리면 '사람이 다섯뿐' 으로 보인다.
/// 실제로 보이는 공간만큼만 쓰고, 나머지는 끌어내려 보게 한다.
void main() {
  const fiveRows = kPanelRowHeight * kPanelMaxRows;
  const twoRows = kPanelRowHeight * 2;

  group('키보드가 올라왔을 때', () {
    test('키보드 위 공간만 쓴다', () {
      // 화면 800, 키보드 340, 칸 아래 300 → 800-340-300-16 = 144
      final h = panelMaxHeightFor(
          screenHeight: 800, keyboardHeight: 340, anchorBottom: 300);
      expect(h, 144);
      expect(h, lessThan(fiveRows), reason: '키보드를 무시하면 목록이 가린다');
    });

    test('칸이 아래에 있을수록 패널이 짧아진다', () {
      final high = panelMaxHeightFor(
          screenHeight: 800, keyboardHeight: 340, anchorBottom: 200);
      final low = panelMaxHeightFor(
          screenHeight: 800, keyboardHeight: 340, anchorBottom: 380);
      expect(low, lessThan(high));
    });
  });

  group('공간이 넉넉할 때', () {
    test('다섯 줄에서 멈춘다 — 더 길면 뒤 화면이 덮인다', () {
      expect(
        panelMaxHeightFor(
            screenHeight: 1200, keyboardHeight: 0, anchorBottom: 120),
        fiveRows,
      );
    });
  });

  group('공간이 없을 때', () {
    test('두 줄은 남긴다 — 한 줄만 보이면 무엇이 떴는지 모른다', () {
      expect(
        panelMaxHeightFor(
            screenHeight: 600, keyboardHeight: 500, anchorBottom: 200),
        twoRows,
      );
    });

    test('음수가 나와도 두 줄', () {
      expect(
        panelMaxHeightFor(
            screenHeight: 400, keyboardHeight: 400, anchorBottom: 300),
        twoRows,
      );
    });
  });
}
