import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/measure_input.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../data/catch_box_item.dart';
import 'catch_box_photo.dart';

/// 두 번 누르거나 입력 화면에서 벌려 열 때 키우는 배율(피드 사진 보기와 같다).
const double catchZoomStep = 2.5;

/// 키운 지점을 가져다 둘 높이(화면 높이 비율). 아래 입력 판을 뺀 화면의
/// 가운데쯤이다.
const double _anchorY = 0.42;

/// 칸을 꽉 채우게 잘라 보인 사진 위 [local] 지점을 사진 안 지점(가로·세로
/// 0~1)으로 바꾼다. [box] 는 칸 크기, [aspect] 는 사진 가로/세로.
Offset coverPointToPhoto(Offset local, Size box, double aspect) {
  // 사진을 가로 aspect × 세로 1 로 보고, 칸을 꽉 채우게 키운 배율.
  final fill = math.max(box.width / aspect, box.height);
  final w = aspect * fill;
  final h = fill;
  return Offset(
    ((local.dx - (box.width - w) / 2) / w).clamp(0.0, 1.0),
    ((local.dy - (box.height - h) / 2) / h).clamp(0.0, 1.0),
  );
}

/// 화면([viewport])에 다 보이게 놓은 사진의 [point](0~1) 를 [scale] 배로 키워
/// [anchor] 자리에 오게 하는 변환. 사진 밖 빈 곳이 보이지 않게 이동값을
/// 자른다(확대 화면이 손으로 움직일 때 지키는 범위와 같다).
Matrix4 zoomOnPhotoPoint({
  required Offset point,
  required Size viewport,
  required double aspect,
  required double scale,
  required Offset anchor,
}) {
  final s = math.max(scale, 1.0);
  final fitW = math.min(viewport.width, viewport.height * aspect);
  final fitH = fitW / aspect;
  final at = Offset(
    (viewport.width - fitW) / 2 + point.dx * fitW,
    (viewport.height - fitH) / 2 + point.dy * fitH,
  );
  final tx = (anchor.dx - s * at.dx).clamp(-(s - 1) * viewport.width, 0.0);
  final ty = (anchor.dy - s * at.dy).clamp(-(s - 1) * viewport.height, 0.0);
  return Matrix4.diagonal3Values(s, s, 1)..setTranslationRaw(tx, ty, 0);
}

/// 사진을 크게 보며 길이(무게)를 적는 화면을 연다.
///
/// 칸은 입력 화면의 [controllers] 를 그대로 쓴다. 그래서 어떻게 닫아도
/// (확인, X, 뒤로 가기) 여기서 적은 값이 입력 화면 칸에 남는다.
/// [focus] 는 사진 안 지점(0~1). 주면 그 지점을 [scale] 배로 키운 채 연다.
Future<void> openCatchPhotoZoom(
  BuildContext context, {
  required List<CatchBoxItem> items,
  required List<TextEditingController> controllers,
  int initialIndex = 0,
  Offset? focus,
  double scale = 1,
}) {
  assert(items.length == controllers.length);
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, __, ___) => CatchPhotoZoomScreen(
        items: items,
        controllers: controllers,
        initialIndex: initialIndex,
        focus: focus,
        scale: scale,
      ),
      // 사진이 그 자리에서 커지는 느낌이 나게 밀어 올리지 않고 겹쳐 보인다.
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

/// 사진을 크게 보며 길이(무게)를 적는 화면 (2026-12-15).
///
/// 두 손가락으로 벌리거나 두 번 누르면 커진다. 키보드가 올라와도 사진은
/// 움직이지 않고 아래 입력 판만 키보드 위로 올라간다 — 키워 둔 눈금 자리가
/// 밀려나지 않게. 여러 장이면 '다음'으로 다음 사진으로 넘어간다.
class CatchPhotoZoomScreen extends StatefulWidget {
  const CatchPhotoZoomScreen({
    super.key,
    required this.items,
    required this.controllers,
    this.initialIndex = 0,
    this.focus,
    this.scale = 1,
  });

  final List<CatchBoxItem> items;
  final List<TextEditingController> controllers;
  final int initialIndex;
  final Offset? focus;
  final double scale;

  @override
  State<CatchPhotoZoomScreen> createState() => _CatchPhotoZoomScreenState();
}

class _CatchPhotoZoomScreenState extends State<CatchPhotoZoomScreen>
    with SingleTickerProviderStateMixin {
  final _zoom = TransformationController();
  final _focusNode = FocusNode();
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  Animation<Matrix4>? _tween;
  Offset? _doubleTapAt;
  late int _index = widget.initialIndex;
  bool _zoomed = false;
  bool _placed = false;

  CatchBoxItem get _item => widget.items[_index];
  bool get _last => _index == widget.items.length - 1;

  @override
  void initState() {
    super.initState();
    _anim.addListener(() {
      final t = _tween;
      if (t != null) _zoom.value = t.value;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_placed) return;
    _placed = true;
    // 처음 배율은 화면 크기를 알아야 정한다. 듣기 전에 넣어 두어 그리는
    // 중에 다시 그리라고 하지 않는다.
    if (widget.scale > 1) _zoom.value = _initial(MediaQuery.sizeOf(context));
    _zoomed = _isZoomed();
    _zoom.addListener(_onZoom);
  }

  Matrix4 _initial(Size size) {
    final aspect = _item.aspectRatio;
    final focus = widget.focus;
    // 사진 비율을 모르면 벌린 자리를 사진 위 자리로 옮길 수 없다 — 가운데를 키운다.
    final known = aspect != null && aspect > 0 && focus != null;
    return zoomOnPhotoPoint(
      point: known ? focus : const Offset(0.5, 0.5),
      viewport: size,
      aspect: known ? aspect : size.aspectRatio,
      scale: widget.scale,
      anchor: Offset(size.width / 2, size.height * _anchorY),
    );
  }

  bool _isZoomed() => _zoom.value.getMaxScaleOnAxis() > 1.05;

  void _onZoom() {
    final zoomed = _isZoomed();
    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
  }

  /// 두 번 누르면 누른 자리를 손가락 아래에 둔 채 키우고, 커져 있으면 되돌린다.
  void _onDoubleTap() {
    final Matrix4 to;
    if (_isZoomed()) {
      to = Matrix4.identity();
    } else {
      final at = _doubleTapAt ?? Offset.zero;
      const grow = catchZoomStep - 1;
      to = Matrix4.diagonal3Values(catchZoomStep, catchZoomStep, 1)
        ..setTranslationRaw(-at.dx * grow, -at.dy * grow, 0);
    }
    _tween = Matrix4Tween(
      begin: _zoom.value,
      end: to,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward(from: 0);
  }

  void _next() {
    if (_last) {
      Navigator.of(context).pop();
      return;
    }
    _anim.stop();
    _zoom.value = Matrix4.identity();
    setState(() => _index++);
  }

  @override
  void dispose() {
    _zoom.removeListener(_onZoom);
    _zoom.dispose();
    _anim.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final weight = _item.target.isWeightRule;
    final total = widget.items.length;
    return Scaffold(
      backgroundColor: AppColors.bg,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(
            // 제스처 예외: 두 번 누른 자리를 기준으로 키우고 줄인다(피드 사진
            // 보기와 같다). 한 번 누르면 키보드를 내린다 — 숫자 자판에는 닫기
            // 키가 없어서 사진을 다시 보려면 이렇게 내려야 한다.
            child: GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
              onDoubleTap: _onDoubleTap,
              child: InteractiveViewer(
                transformationController: _zoom,
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: CatchBoxPhoto(
                    key: ValueKey(_item.id),
                    item: _item,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          // 모든 조각을 자리 지정으로 둔다. 자리 지정이 아닌 조각이 있으면 그
          // 크기로 겹침 판이 줄어들어 사진이 위 띠 높이만큼만 그려진다.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    AppIconButton(
                      icon: LucideIcons.x,
                      filled: true,
                      semanticLabel: '닫기',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: _zoomed
                          ? const SizedBox.shrink()
                          : Text(
                              '두 손가락으로 벌리거나 두 번 누르면 커져요',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodySm.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                    ),
                    // 닫기 버튼과 폭을 맞춰 안내 글씨가 가운데에 오게 한다.
                    SizedBox(
                      width: AppSpacing.mega,
                      child: total > 1
                          ? Text(
                              '${_index + 1}/$total',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodySm.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.viewInsetsOf(context).bottom,
            child: ClipRRect(
              borderRadius: AppRadius.brTopXl,
              child: ColoredBox(
                color: AppColors.surface1,
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.only(bottom: AppSpacing.xl),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.xl,
                      AppSpacing.xl,
                      0,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            controller: widget.controllers[_index],
                            focusNode: _focusNode,
                            size: AppTextFieldSize.lg,
                            hint: weight ? '무게' : '길이',
                            unit: weight ? 'g' : 'cm',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: measureInputFormatters(),
                            onSubmitted: (_) => _next(),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        AppButton(
                          label: _last ? '확인' : '다음',
                          fullWidth: false,
                          onPressed: _next,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
