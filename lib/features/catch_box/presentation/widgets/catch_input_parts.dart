import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../data/catch_box_item.dart';
import 'catch_box_photo.dart';
import 'catch_photo_zoom.dart';

// 조과 입력 화면(개인 한 장 · 리그 한 장 · 여러 장)이 함께 쓰는 조각
// (2026-12-15 화면 정리). 화면마다 모양이 달라 보이지 않게 한곳에 둔다.

/// 찍은 시각 'M.d HH:mm'.
String catchShotTime(CatchBoxItem item) =>
    DateFormat('M.d HH:mm').format(item.stamp.deviceTime);

/// 칸 위 이름표. [note] 는 옆에 흐리게('선택' 같은 것).
class CatchInputLabel extends StatelessWidget {
  const CatchInputLabel(this.text, {super.key, this.note});

  final String text;
  final String? note;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Text(
        text,
        style: AppTextStyles.bodySm.copyWith(
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      if (note case final note?) ...[
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            note,
            style: AppTextStyles.bodySm.copyWith(color: AppColors.textTertiary),
          ),
        ),
      ],
    ],
  );
}

/// 화면 아래 등록 버튼 하나. 본문 Column 끝에 두면 키보드가 올라올 때
/// 키보드 바로 위에 붙는다.
class CatchInputSubmitBar extends StatelessWidget {
  const CatchInputSubmitBar({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: AppSpacing.xl),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.xl,
        0,
      ),
      child: AppButton(
        label: label,
        fullWidth: true,
        loading: loading,
        onPressed: onPressed,
      ),
    ),
  );
}

/// 길이 칸 아래 런커 안내 한 줄(길이로 재는 경우만).
class CatchLunkerHint extends StatelessWidget {
  const CatchLunkerHint({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(
        LucideIcons.award,
        size: AppIconSize.sm,
        color: AppColors.gold,
      ),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Text(
          '50cm 이상이면 런커 배지를 받아요',
          style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary),
        ),
      ),
    ],
  );
}

/// 장소 칸 오른쪽 자리(`AppTextField.suffixIcon`). 가져오는 중이면 작은
/// 원, 아니면 현재 위치 버튼.
class CatchLocateButton extends StatelessWidget {
  const CatchLocateButton({
    super.key,
    required this.fetching,
    required this.onTap,
  });

  final bool fetching;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (fetching) {
      return const Padding(
        padding: EdgeInsets.only(right: AppSpacing.lg),
        child: Align(
          widthFactor: 1,
          heightFactor: 1,
          child: SizedBox.square(
            dimension: AppIconSize.sm,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: AppIconButton(
        icon: LucideIcons.locate,
        onTap: onTap,
        semanticLabel: '현재 위치',
        size: AppIconButtonSize.sm,
        color: AppColors.textSecondary,
      ),
    );
  }
}

/// 한 장 입력 화면의 사진. 4:3 으로 잘라 보이고, 누르면 크게 보는 화면을
/// 1배로, 두 손가락으로 벌리면 벌린 자리를 키운 채로 연다(버튼은 따로 없다 —
/// 사진 아래 한 줄로만 알린다). 크게 보는 화면의 칸은 [controller] 를 같이 쓴다.
class CatchInputPhoto extends StatefulWidget {
  const CatchInputPhoto({
    super.key,
    required this.item,
    required this.controller,
  });

  final CatchBoxItem item;
  final TextEditingController controller;

  @override
  State<CatchInputPhoto> createState() => _CatchInputPhotoState();
}

class _CatchInputPhotoState extends State<CatchInputPhoto> {
  /// 손가락 사이가 이만큼 벌어지면 연다. 살짝 닿은 정도로는 열지 않는다.
  static const _openAt = 1.12;

  /// 열려 있는 동안 다시 열지 않는다(벌리는 동안 매 순간 불린다).
  bool _open = false;

  Future<void> _show({Offset? focus, double scale = 1}) async {
    if (_open) return;
    _open = true;
    try {
      await openCatchPhotoZoom(
        context,
        items: [widget.item],
        controllers: [widget.controller],
        focus: focus,
        scale: scale,
      );
    } finally {
      _open = false;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails d, Size box) {
    if (d.pointerCount < 2 || d.scale < _openAt) return;
    final aspect = widget.item.aspectRatio;
    _show(
      focus: aspect == null || aspect <= 0
          ? null
          : coverPointToPhoto(d.localFocalPoint, box, aspect),
      scale: catchZoomStep,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: AppRadius.brLg,
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: LayoutBuilder(
              builder: (context, box) =>
                  // 제스처 예외: 두 손가락 벌리기는 공통 누르기 부품이 받지
                  // 못한다. 한 손가락으로 끌면 목록이 먼저 가져가서(끌기가
                  // 더 짧은 거리에서 이긴다) 목록은 그대로 끌린다.
                  GestureDetector(
                    key: const Key('catch-photo'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _show,
                    onScaleUpdate: (d) => _onScaleUpdate(d, box.biggest),
                    child: CatchBoxPhoto(item: widget.item, fit: BoxFit.cover),
                  ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          '${catchShotTime(widget.item)} 촬영 · 누르면 크게 보여요',
          style: AppTextStyles.bodySm.copyWith(color: AppColors.textTertiary),
        ),
      ],
    );
  }
}
