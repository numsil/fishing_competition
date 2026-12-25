import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/winter_season.dart';
import '../../../../core/widgets/app_svg.dart';

/// 피드 맨 위의 NAKSTAR 글자.
///
/// 겨울(12~2월)에는 글자 위에 눈이 쌓인 그림을 쓴다. 눈은 글자 위로 살짝
/// 올라오게 그리고, 차지하는 자리는 원래 글자와 똑같이 둬서 옆의 알림 종이
/// 밀리지 않게 한다.
///
/// 원래 글자(nakstar.svg)는 사진 띠·빈 화면에도 쓰이므로 그대로 둔다.
class FeedBrandLogo extends StatelessWidget {
  const FeedBrandLogo({super.key});

  static const String asset = 'assets/images/nakstar.svg';
  static const String winterAsset = 'assets/images/nakstar_winter.png';

  /// 글자 높이(pt).
  static const double height = 26;

  /// nakstar.svg 의 가로:세로(487.98 : 124.59)에 맞춘 가로.
  static const double width = height * 487.98 / 124.59;

  /// 겨울 그림에서 글자 위로 올라온 눈의 높이.
  /// 그림은 3배 크기로 글자 78px 위에 눈 10px 이다.
  static const double winterSnowTop = height * 10 / 78;

  @override
  Widget build(BuildContext context) {
    if (!WinterSeason.isOn()) {
      return const SizedBox(
        width: width,
        height: height,
        child: AppSvg(asset,
            width: width, height: height, color: AppColors.textPrimary),
      );
    }
    return SizedBox(
      width: width,
      height: height,
      child: OverflowBox(
        maxHeight: height + winterSnowTop,
        alignment: Alignment.bottomCenter,
        child: Image.asset(
          winterAsset,
          width: width,
          height: height + winterSnowTop,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
