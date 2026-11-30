import 'package:flutter/material.dart';

/// 검색칸 아래 떠오르는 목록(오버레이 패널)이 차지할 높이.
///
/// 두 가지에 묶인다.
///
/// 1. **키보드 위까지만.** 칸 아래부터 키보드 윗변까지가 실제로 보이는
///    공간이다. '화면 높이의 절반' 같은 어림값을 쓰면 폰에서는 목록의
///    절반이 키보드에 가려, 사람이 더 있는데도 '다섯 명뿐' 으로 보인다.
/// 2. **다섯 줄까지만.** 더 길어지면 뒤 화면이 안 보여 덮인 것처럼
///    읽힌다. 나머지는 끌어내려 본다 — 스크롤바가 더 있다고 알려 준다.
const double kPanelRowHeight = 56; // 아바타 36 + 위아래 여백
const int kPanelMaxRows = 5;
const double _gapBelow = 16; // 패널 아래 숨 쉴 틈

/// 산술만 떼어 낸 것. 화면 없이도 검증할 수 있다.
///
/// [anchorBottom] 은 검색칸 아랫변의 화면 위에서부터의 거리,
/// [keyboardHeight] 는 올라온 키보드 높이(없으면 0)다.
double panelMaxHeightFor({
  required double screenHeight,
  required double keyboardHeight,
  required double anchorBottom,
}) {
  final visible = screenHeight - keyboardHeight - anchorBottom - _gapBelow;
  // 너무 좁으면(가로 모드 등) 두 줄은 보이게 바닥을 깔아 둔다. 한 줄만
  // 남기면 무엇이 떴는지도 모른 채 끌어야 한다.
  return visible.clamp(kPanelRowHeight * 2, kPanelRowHeight * kPanelMaxRows);
}

/// 실제 화면에서 쟀을 때. [anchorKey] 는 검색칸에 달아 둔 키다.
double panelMaxHeight(BuildContext context, GlobalKey anchorKey) {
  final media = MediaQuery.of(context);
  final box = anchorKey.currentContext?.findRenderObject() as RenderBox?;
  // 아직 못 쟀으면 화면 위쪽 어딘가로 가정한다. 한 프레임 뒤면 제대로 된
  // 값이 들어온다.
  final anchorBottom = (box != null && box.hasSize)
      ? box.localToGlobal(Offset(0, box.size.height)).dy
      : media.size.height * 0.2;

  return panelMaxHeightFor(
    screenHeight: media.size.height,
    keyboardHeight: media.viewInsets.bottom,
    anchorBottom: anchorBottom,
  );
}
