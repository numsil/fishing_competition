import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'watermark_spec.dart';

const _logoAsset = 'assets/images/nakstar.svg';
const _verifiedLabel = '✓ 낚스타 인증';
const _url = 'nakstar.app';

/// 사진 아래에 슬림 B 워터마크를 그린 새 이미지 (스펙 §6-2). 크기는 그대로.
///
/// ```
/// 48.5cm  @배스왕 [✓ 낚스타 인증]          NAKSTAR
///         백곡지 리그 · 2026.12.14 06:32   nakstar.app
/// ```
/// 블록들은 아래쪽 끝을 맞추고, 띠는 아래로 갈수록 어두워진다. 이름과
/// 인증 표시는 있을 때만 그린다 — 둘 다 없으면 가운데는 아래 줄뿐이다.
Future<ui.Image> drawCatchWatermark(ui.Image photo, WatermarkSpec spec) async {
  final logo = await vg.loadPicture(const SvgAssetLoader(_logoAsset), null);
  final painters = <TextPainter>[];
  try {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImage(photo, Offset.zero, Paint());
    _paintBand(
      canvas,
      Size(photo.width.toDouble(), photo.height.toDouble()),
      spec,
      logo,
      painters,
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(photo.width, photo.height);
    } finally {
      picture.dispose();
    }
  } finally {
    for (final p in painters) {
      p.dispose();
    }
    logo.picture.dispose();
  }
}

/// 사진 파일 바이트에 워터마크를 그려 JPEG(품질 92)로 돌려준다.
Future<Uint8List> renderCatchWatermark(
    Uint8List photoBytes, WatermarkSpec spec) async {
  final codec = await ui.instantiateImageCodec(photoBytes);
  final ui.Image photo;
  try {
    photo = (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
  final width = photo.width;
  final height = photo.height;
  final ui.Image marked;
  try {
    marked = await drawCatchWatermark(photo, spec);
  } finally {
    photo.dispose();
  }
  final ByteData? png;
  try {
    png = await marked.toByteData(format: ui.ImageByteFormat.png);
  } finally {
    marked.dispose();
  }
  if (png == null) throw StateError('워터마크 이미지를 만들지 못했어요');
  return FlutterImageCompress.compressWithList(
    png.buffer.asUint8List(),
    quality: 92,
    format: CompressFormat.jpeg,
    minWidth: width,
    minHeight: height,
  );
}

void _paintBand(
  Canvas canvas,
  Size size,
  WatermarkSpec spec,
  PictureInfo logo,
  List<TextPainter> painters,
) {
  final l = WatermarkLayout.forWidth(size.width);

  TextPainter text(
    String s,
    double fontSize, {
    Color color = AppColors.textPrimary,
    double? letterSpacing,
    double maxWidth = double.infinity,
  }) {
    final p = TextPainter(
      text: TextSpan(
        text: s,
        style: AppTextStyles.body.copyWith(
          fontFamily: AppTextStyles.fontFamily,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: color,
          height: 1,
          letterSpacing: letterSpacing,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(0, maxWidth));
    painters.add(p);
    return p;
  }

  // 왼쪽: 큰 숫자 + 단위.
  final number = spec.number;
  final numberPainter = number == null ? null : text(number, l.numberSize);
  final unitPainter = number == null || spec.unit == null
      ? null
      : text(spec.unit!, l.unitSize);
  final numberW = numberPainter == null
      ? 0.0
      : numberPainter.width +
          (unitPainter == null ? 0 : l.unitGap + unitPainter.width);
  final numberH = numberPainter?.height ?? 0.0;

  // 오른쪽: 로고 + nakstar.app.
  final url = text(
    _url,
    l.urlSize,
    color: AppColors.textPrimary.withValues(alpha: .75),
    letterSpacing: l.urlSize * .02,
  );
  final rightW = math.max(l.logoWidth, url.width);
  final rightH = l.logoHeight + l.urlGap + url.height;

  // 가운데 위 줄: 이름 + 인증 알약(각각 있을 때만). 아래 줄: 리그·일시.
  // 남는 폭을 넘으면 말줄임 — 알약은 그대로 두고 이름을 줄인다. 이름 둘
  // 자리가 한 글자도 안 되면 이름은 빼고 그린다(로고와 겹치지 않게).
  final middleX = l.padSide + (numberPainter == null ? 0 : numberW + l.gap);
  final middleMaxW = size.width - l.padSide - rightW - l.gap - middleX;
  final pill = spec.verified
      ? text(_verifiedLabel, l.pillSize,
          color: AppColors.onAccent, maxWidth: middleMaxW - l.pillPadH * 2)
      : null;
  final pillW = pill == null ? 0.0 : pill.width + l.pillPadH * 2;
  final pillH = pill == null ? 0.0 : pill.height + l.pillPadV * 2;
  final accountMaxW =
      middleMaxW - (pill == null ? 0 : pillW + l.accountGap);
  final account = spec.account == null || accountMaxW < l.metaSize
      ? null
      : text(spec.account!, l.metaSize, maxWidth: accountMaxW);
  final topH = math.max(pillH, account?.height ?? 0.0);
  final meta = text(
    spec.meta,
    l.metaSize,
    color: AppColors.textPrimary.withValues(alpha: .88),
    maxWidth: middleMaxW,
  );
  final middleH = (topH == 0 ? 0 : topH + l.metaGap) + meta.height;

  final blockH = math.max(numberH, math.max(middleH, rightH));
  final bandH = l.padTop + blockH + l.padBottom;
  final bandTop = size.height - bandH;
  final bottom = size.height - l.padBottom;

  // 띠: 아래에서 위로 .74 → .38(55%) → 0.
  final band = Rect.fromLTWH(0, bandTop, size.width, bandH);
  canvas.drawRect(
    band,
    Paint()
      ..shader = ui.Gradient.linear(
        band.bottomLeft,
        band.topLeft,
        [
          AppColors.bg.withValues(alpha: .74),
          AppColors.bg.withValues(alpha: .38),
          AppColors.bg.withValues(alpha: 0),
        ],
        const [0, .55, 1],
      ),
  );

  if (numberPainter != null) {
    final numberTop = bottom - numberPainter.height;
    numberPainter.paint(canvas, Offset(l.padSide, numberTop));
    if (unitPainter != null) {
      // 단위는 숫자와 글자 바닥선(baseline)을 맞춘다.
      final baseline = numberTop +
          numberPainter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      unitPainter.paint(
        canvas,
        Offset(
          l.padSide + numberPainter.width + l.unitGap,
          baseline -
              unitPainter
                  .computeDistanceToActualBaseline(TextBaseline.alphabetic),
        ),
      );
    }
  }

  // 위 줄의 이름과 알약은 세로 가운데를 맞춘다.
  final topY = bottom - middleH;
  if (account != null) {
    account.paint(
        canvas, Offset(middleX, topY + (topH - account.height) / 2));
  }
  if (pill != null) {
    final pillX =
        account == null ? middleX : middleX + account.width + l.accountGap;
    final pillRect =
        Rect.fromLTWH(pillX, topY + (topH - pillH) / 2, pillW, pillH);
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, Radius.circular(pillH / 2)),
      Paint()..color = AppColors.accent,
    );
    pill.paint(canvas, Offset(pillX + l.pillPadH, pillRect.top + l.pillPadV));
  }
  meta.paint(canvas, Offset(middleX, bottom - meta.height));

  // 로고는 흰색으로 입혀서 그린다.
  final right = size.width - l.padSide;
  final logoTop = bottom - rightH;
  canvas.save();
  canvas.translate(right - l.logoWidth, logoTop);
  canvas.scale(
      l.logoWidth / logo.size.width, l.logoHeight / logo.size.height);
  canvas.saveLayer(
    Offset.zero & logo.size,
    Paint()
      ..colorFilter =
          const ColorFilter.mode(AppColors.textPrimary, BlendMode.srcIn),
  );
  canvas.drawPicture(logo.picture);
  canvas.restore();
  canvas.restore();
  url.paint(canvas, Offset(right - url.width, bottom - url.height));
}
