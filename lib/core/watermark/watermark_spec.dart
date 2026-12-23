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
    this.account,
  });

  /// 큰 숫자. null 이면 숫자 블록을 그리지 않는다.
  final String? number;

  /// 'cm' 또는 'g'. 숫자가 없으면 null.
  final String? unit;

  /// '✓ 낚스타 인증' 표시 여부 (스펙 §6-3).
  final bool verified;

  /// 아래 줄: '리그명 · 일시' 또는 '개인 기록 · 일시'. 장소는 넣지 않는다.
  final String meta;

  /// 잡은 사람의 '@고유 이름'. null 이면 그리지 않는다.
  final String? account;
}

/// 글 정보로 워터마크 내용을 정한다.
///
/// - 무게 규칙 리그는 무게(g), 그 밖에는 길이(cm). 값이 없으면 숫자 없음.
/// - 인증 표시는 [verified] 가 true 일 때만. 붙여도 되는지는
///   [personalRecordVerifiedMark]·[leagueCatchVerifiedMark] 가 정한다.
/// - 일시는 촬영 시각, 없으면(예전 글) 등록 시각. 폰 시간대로 쓴다.
/// - 이름은 잡은 사람의 고유 이름 [userKey] 를 '@' 와 함께 (2026-12-21
///   사용자 결정). 닉네임은 남과 겹칠 수 있어서 쓰지 않는다. 없으면 빼고 그린다.
WatermarkSpec watermarkSpecFor({
  double? length,
  double? weight,
  required bool weightRule,
  bool verified = false,
  DateTime? capturedAt,
  required DateTime createdAt,
  String? leagueTitle,
  String? userKey,
}) {
  final value = weightRule ? weight : length;
  final number = value == null
      ? null
      : NumberFormat(weightRule ? '0' : '0.#').format(value);
  final when =
      DateFormat('yyyy.MM.dd HH:mm').format((capturedAt ?? createdAt).toLocal());
  final key = userKey?.trim() ?? '';
  return WatermarkSpec(
    number: number,
    unit: number == null ? null : (weightRule ? 'g' : 'cm'),
    verified: verified,
    meta: '${leagueTitle ?? '개인 기록'} · $when',
    account: key.isEmpty ? null : '@$key',
  );
}

// 인증 마크는 앱에 '인증' 이 떠 있고 결과가 더는 바뀌지 않는 조과에만
// 붙인다 (스펙 §6-3, 2026-12-15 사용자 결정). 이미 앱 밖으로 나간 사진은
// 고칠 수 없기 때문이다. 업로드 직후 갤러리 사본에는 붙이지 않는다.

/// 개인 기록 "사진 저장": 심사 승인(앱에 '인증')일 때만.
bool personalRecordVerifiedMark({required String reviewStatus}) =>
    reviewStatus == 'approved';

/// 리그 조과 "사진 저장": 승인 + 리그가 끝난 뒤에만. 진행 중에는 호스트가
/// 보류할 수 있다(심사 탭은 진행 중에만 보인다). 취소된 리그는 붙이지 않는다.
bool leagueCatchVerifiedMark({
  required String reviewStatus,
  required String leagueStatus,
}) =>
    reviewStatus == 'approved' && leagueStatus == 'completed';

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
    required this.accountGap,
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
        accountGap: w * .014,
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

  /// 아래 줄 글자와 위 간격. 이름(@고유 이름)도 이 크기로 쓴다.
  final double metaSize, metaGap;

  /// 이름과 인증 알약 사이 간격.
  final double accountGap;

  /// 로고 크기.
  final double logoWidth, logoHeight;

  /// 'nakstar.app' 글자와 위 간격.
  final double urlSize, urlGap;
}
