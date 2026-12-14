import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// 워터마크에 쓸 내용 (스펙 §6). 사진이 앱 밖으로 나갈 때만 쓴다.
@immutable
class WatermarkSpec {
  const WatermarkSpec({
    required this.number,
    required this.unit,
    required this.verified,
    required this.meta,
  });

  /// 큰 숫자. null 이면 숫자 블록을 그리지 않는다.
  final String? number;

  /// 'cm' 또는 'g'. 숫자가 없으면 null.
  final String? unit;

  /// '✓ 낚스타 인증' 표시 여부 — 서버가 촬영 시각을 확인한 사진만.
  final bool verified;

  /// 아래 줄: '리그명 · 일시' 또는 '개인 기록 · 일시'. 장소는 넣지 않는다.
  final String meta;
}

/// 글 정보로 워터마크 내용을 정한다.
///
/// - 무게 규칙 리그는 무게(g), 그 밖에는 길이(cm). 값이 없으면 숫자 없음.
/// - 인증 표시는 [captureVerified] 가 true 일 때만.
/// - 일시는 촬영 시각, 없으면(예전 글) 등록 시각. 폰 시간대로 쓴다.
WatermarkSpec watermarkSpecFor({
  double? length,
  double? weight,
  required bool weightRule,
  bool? captureVerified,
  DateTime? capturedAt,
  required DateTime createdAt,
  String? leagueTitle,
}) {
  final value = weightRule ? weight : length;
  final number = value == null
      ? null
      : NumberFormat(weightRule ? '0' : '0.#').format(value);
  final when =
      DateFormat('yyyy.MM.dd HH:mm').format((capturedAt ?? createdAt).toLocal());
  return WatermarkSpec(
    number: number,
    unit: number == null ? null : (weightRule ? 'g' : 'cm'),
    verified: captureVerified == true,
    meta: '${leagueTitle ?? '개인 기록'} · $when',
  );
}

/// 슬림 B 시안의 치수. 모두 사진 폭에 비례한다.
@immutable
class WatermarkLayout {
  const WatermarkLayout._({
    required this.padTop,
    required this.padSide,
    required this.padBottom,
    required this.gap,
    required this.numberSize,
    required this.unitSize,
    required this.unitGap,
    required this.pillSize,
    required this.pillPadV,
    required this.pillPadH,
    required this.metaSize,
    required this.metaGap,
    required this.logoWidth,
    required this.logoHeight,
    required this.urlSize,
    required this.urlGap,
  });

  factory WatermarkLayout.forWidth(double w) => WatermarkLayout._(
        padTop: w * .08,
        padSide: w * .04,
        padBottom: w * .034,
        gap: w * .026,
        numberSize: w * .08,
        unitSize: w * .04,
        unitGap: w * .005,
        pillSize: w * .025,
        pillPadV: w * .005,
        pillPadH: w * .018,
        metaSize: w * .028,
        metaGap: w * .009,
        logoWidth: w * .17,
        logoHeight: w * .17 * logoAspect,
        urlSize: w * .023,
        urlGap: w * .008,
      );

  /// nakstar.svg 의 viewBox 높이 / 폭.
  static const double logoAspect = 124.59 / 487.98;

  /// 띠 위·옆·아래 여백과 블록 사이 간격.
  final double padTop, padSide, padBottom, gap;

  /// 큰 숫자, 단위 글자와 숫자와의 간격.
  final double numberSize, unitSize, unitGap;

  /// 인증 알약 글자와 안쪽 여백(세로·가로).
  final double pillSize, pillPadV, pillPadH;

  /// 아래 줄 글자와 위 간격.
  final double metaSize, metaGap;

  /// 로고 크기.
  final double logoWidth, logoHeight;

  /// 'nakstar.app' 글자와 위 간격.
  final double urlSize, urlGap;
}
