import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../catch_box/data/catch_box_item.dart';
import '../../../catch_box/data/catch_box_providers.dart';
import '../../../catch_box/presentation/widgets/catch_box_photo.dart';

/// 리그 조과 입력. 사진은 이미 보관함에 있다 — 여기서는 측정값과 메모를
/// 적어 "올릴 준비 됨"으로 바꾸고, 올리기는 업로더가 한다(스펙 §5-3).
///
/// 사진을 다시 찍는 버튼은 없다. 다시 찍으려면 보관함에서 지우고 새로 찍는다.
class LeagueCatchScreen extends ConsumerStatefulWidget {
  const LeagueCatchScreen({super.key, required this.item});

  /// 보관함에 들어간 리그 조과 사진.
  final CatchBoxItem item;

  @override
  ConsumerState<LeagueCatchScreen> createState() => _LeagueCatchScreenState();
}

class _LeagueCatchScreenState extends ConsumerState<LeagueCatchScreen> {
  final _measureCtrl = TextEditingController();
  final _captionCtrl = TextEditingController();
  bool _submitting = false;

  CatchBoxItem get _item => widget.item;
  bool get _isWeightRule => _item.target.isWeightRule;

  @override
  void initState() {
    super.initState();
    // 다시 연 항목은 적어 둔 값을 그대로 보여 준다.
    final measured = _isWeightRule ? _item.weight : _item.length;
    if (measured != null) _measureCtrl.text = _numberText(measured);
    _captionCtrl.text = _item.caption ?? '';
  }

  @override
  void dispose() {
    _measureCtrl.dispose();
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final val = double.tryParse(_measureCtrl.text.trim());
    if (val == null || val <= 0) {
      AppSnackBar.warning(context, _isWeightRule ? '무게를 입력해주세요' : '길이를 입력해주세요');
      return;
    }
    final caption = _captionCtrl.text.trim();

    setState(() => _submitting = true);
    try {
      await ref.read(catchBoxStoreProvider).put(_item.copyWith(
            length: _isWeightRule ? null : val,
            weight: _isWeightRule ? val : null,
            caption: caption.isEmpty ? null : caption,
            status: CatchBoxStatus.queued,
            attempts: 0,
            nextAttemptAt: null,
            rejectReason: null,
          ));
    } catch (e) {
      debugPrint('[LeagueCatch] 보관함 저장 실패: $e');
      if (!mounted) return;
      setState(() => _submitting = false);
      AppSnackBar.error(context, '보관함에 저장하지 못했어요. 다시 시도해주세요.');
      return;
    }
    if (!mounted) return;
    unawaited(kickCatchBoxUpload(ref, userId: _item.userId));
    AppSnackBar.success(context, '보관함에 넣었어요. 인터넷이 되면 자동으로 올라가요');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final divColor = context.isDark ? AppColors.surface3 : AppColors.lightDivider;

    final measureLabel = _isWeightRule ? '무게 (g)' : '길이 (cm)';
    final measureHint = _isWeightRule ? '예) 1250' : '예) 42.5';
    final measureSuffix = _isWeightRule ? 'g' : 'cm';

    return Scaffold(
      backgroundColor: context.isDark ? AppColors.bg : AppColors.lightBg,
      appBar: AppAppBar(
        leadingIcon: LucideIcons.x,
        leadingSemanticLabel: '닫기',
        titleWidget: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('조과 등록',
                style: AppTextStyles.h3
                    .copyWith(color: AppColors.textPrimary)),
            Text(_item.target.label,
                style: AppTextStyles.label
                    .copyWith(color: AppColors.textSecondary)),
          ],
        ),
        actions: [
          AppButton(
            label: '등록',
            size: AppButtonSize.sm,
            variant: AppButtonVariant.quiet,
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
        children: [
          // ── 사진 (보관함) ──────────────────────────
          Container(
            key: const Key('catch-photo'),
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: AppRadius.brLg,
              border: Border.all(color: context.accentColor, width: 2),
            ),
            child: AspectRatio(
              aspectRatio: (_item.aspectRatio ?? (4 / 3)).clamp(0.8, 1.91),
              child: ClipRRect(
                borderRadius: AppRadius.brMd,
                child: CatchBoxPhoto(item: _item),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // ── 계측값 입력 (룰에 따라 하나만) ─────────
          AppSectionHeader(title: measureLabel),
          const SizedBox(height: 10),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            radius: 14,
            borderColor: divColor,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TextField(
                    controller: _measureCtrl,
                    autofocus: false,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    style: AppTextStyles.h1,
                    decoration: InputDecoration(
                      hintText: measureHint,
                      hintStyle: AppTextStyles.h1.copyWith(color: divColor),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                Text(measureSuffix,
                    style: AppTextStyles.h2.copyWith(color: sub)),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ── 메모 ──────────────────────────────────
          AppSectionHeader(title: '메모 (선택)'),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            radius: 12,
            borderColor: divColor,
            child: TextField(
              controller: _captionCtrl,
              maxLines: 3,
              style: AppTextStyles.body,
              decoration: InputDecoration(
                hintText: '조과 상황, 사용한 루어 등을 자유롭게 입력하세요',
                hintStyle: AppTextStyles.bodySm.copyWith(color: sub),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(14),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // ── 런커 안내 (길이 기준 대회만) ────────────
          if (!_isWeightRule)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.08),
                borderRadius: AppRadius.brSm,
              ),
              child: Row(children: [
                Icon(LucideIcons.award, size: AppIconSize.sm, color: AppColors.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('50cm 이상이면 자동으로 런커 배지가 부여됩니다',
                      style: AppTextStyles.bodySm.copyWith(color: AppColors.gold, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
        ],
      ),

      // ── 하단 등록 버튼 ────────────────────────────
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: AppButton(
            fullWidth: true,
            label: '조과 등록하기',
            onPressed: _submitting ? null : _submit,
            loading: _submitting,
          ),
        ),
      ),
    );
  }
}

/// 48.0 → "48", 48.5 → "48.5".
String _numberText(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();
