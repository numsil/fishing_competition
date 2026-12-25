import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/measure_input.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../catch_box/data/catch_box_item.dart';
import '../../../catch_box/data/catch_box_providers.dart';
import '../../../catch_box/presentation/widgets/catch_input_parts.dart';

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
    final val = parseMeasure(_measureCtrl.text);
    final err = measureRangeError(val, isWeight: _isWeightRule);
    if (err != null) {
      AppSnackBar.warning(context, err);
      return;
    }
    final caption = _captionCtrl.text.trim();

    setState(() => _submitting = true);
    final CatchBoxItem? saved;
    try {
      // 지금 저장된 내용에 적는다. 찍은 곳 좌표는 이 화면이 열린 뒤에 도착할
      // 수 있어서, 열 때 받은 사본을 통째로 쓰면 그 좌표가 지워진다
      // (2026-12-25 아이폰에서 리그 조과에 찍은 곳이 안 남음).
      saved = await ref.read(catchBoxStoreProvider).update(
            _item,
            (cur) => cur.copyWith(
              length: _isWeightRule ? null : val,
              weight: _isWeightRule ? val : null,
              caption: caption.isEmpty ? null : caption,
              status: CatchBoxStatus.queued,
              attempts: 0,
              nextAttemptAt: null,
              rejectReason: null,
            ),
          );
    } catch (e) {
      debugPrint('[LeagueCatch] 보관함 저장 실패: $e');
      if (!mounted) return;
      setState(() => _submitting = false);
      AppSnackBar.error(context, '보관함에 저장하지 못했어요. 다시 시도해 주세요.');
      return;
    }
    if (!mounted) return;
    if (saved == null) {
      // 그 사이 보관함에서 지워졌다. 되살리지 않는다.
      AppSnackBar.warning(context, '보관함에서 지워진 사진이라 등록하지 못했어요.');
      Navigator.pop(context, false);
      return;
    }
    unawaited(kickCatchBoxUpload(ref, userId: _item.userId));
    AppSnackBar.success(context, '보관함에 넣었어요. 인터넷이 되면 자동으로 올라가요');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final weight = _isWeightRule;
    return Scaffold(
      appBar: AppAppBar(
        leadingIcon: LucideIcons.x,
        leadingSemanticLabel: '닫기',
        titleWidget: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '조과 등록',
              style: AppTextStyles.h3.copyWith(color: AppColors.textPrimary),
            ),
            Text(
              _item.target.label,
              style: AppTextStyles.bodySm.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      // 등록 버튼은 아래 하나. 본문 끝에 두어 키보드가 올라오면 바로 위에 붙는다.
      body: Column(
        children: [
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.xxxl,
              ),
              children: [
                CatchInputPhoto(item: _item, controller: _measureCtrl),
                const SizedBox(height: AppSpacing.xxl),
                CatchInputLabel(weight ? '무게' : '길이'),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: _measureCtrl,
                  size: AppTextFieldSize.xl,
                  hint: weight ? '0' : '0.0',
                  unit: weight ? 'g' : 'cm',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: measureInputFormatters(),
                ),
                if (!weight) ...[
                  const SizedBox(height: AppSpacing.md),
                  const CatchLunkerHint(),
                ],
                const SizedBox(height: AppSpacing.xxxl),
                const CatchInputLabel('메모', note: '선택'),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _captionCtrl,
                  hint: '쓴 루어, 물때 같은 걸 적어 두세요',
                  maxLines: 3,
                ),
              ],
            ),
          ),
          CatchInputSubmitBar(
            label: '등록하기',
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}

/// 48.0 → "48", 48.5 → "48.5".
String _numberText(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();
