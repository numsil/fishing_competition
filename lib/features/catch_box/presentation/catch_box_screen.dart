import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/extensions/theme_extensions.dart';
import '../../../core/services/catch_camera_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icon_size.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_app_bar.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/app_list_row.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/app_tappable.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../data/catch_box_actions.dart';
import '../data/catch_box_item.dart';
import '../data/catch_box_providers.dart';
import '../data/gallery_copy.dart';
import 'capture_flow.dart';
import 'widgets/catch_box_photo.dart';

/// 보관함: 낚스타 카메라로 찍고 아직 올라가지 않은 조과 사진들.
///
/// 인터넷 없이도 열린다. 대상(리그 / 개인 기록)별로 묶어 보여 주고, 입력·
/// 다시 보내기·개인 기록으로 옮기기·지우기를 여기서 한다.
class CatchBoxScreen extends ConsumerStatefulWidget {
  const CatchBoxScreen({super.key});

  @override
  ConsumerState<CatchBoxScreen> createState() => _CatchBoxScreenState();
}

class _CatchBoxScreenState extends ConsumerState<CatchBoxScreen> {
  bool _uploading = false;

  Future<void> _uploadNow() async {
    setState(() => _uploading = true);
    try {
      await kickCatchBoxUpload(ref, force: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub =
        context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final items = ref.watch(catchBoxItemsProvider);
    final list = items.valueOrNull ?? const <CatchBoxItem>[];
    final sendable = list.any((i) =>
        i.status == CatchBoxStatus.queued ||
        i.status == CatchBoxStatus.failed ||
        i.status == CatchBoxStatus.uploading);

    return Scaffold(
      appBar: const AppAppBar(title: '보관함'),
      body: Column(children: [
        const _GalleryCopyRow(),
        Expanded(
          child: items.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => EmptyState(
              icon: LucideIcons.inbox,
              message: '보관함을 읽지 못했어요',
              subMessage: '앱을 다시 열어 주세요',
              subColor: sub,
            ),
            data: (all) => all.isEmpty
                ? EmptyState(
                    icon: LucideIcons.inbox,
                    message: '보관함이 비어 있어요',
                    subMessage: '낚스타 카메라로 찍은 조과는 올라가기 전까지 여기 있어요',
                    subColor: sub,
                  )
                : _BoxList(items: all, sub: sub),
          ),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.only(bottom: AppSpacing.xl),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl, AppSpacing.md, AppSpacing.xl, 0),
          child: Row(children: [
            Expanded(
              child: AppButton(
                label: '촬영하기',
                fullWidth: true,
                variant: AppButtonVariant.secondary,
                onPressed: () =>
                    startCaptureFlow(context, ref, chooseTarget: true),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppButton(
                label: '지금 올리기',
                fullWidth: true,
                loading: _uploading,
                onPressed: sendable ? _uploadNow : null,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 맨 위 "갤러리에 사본 저장" 스위치 (스펙 §6-1). 기본은 켜짐.
///
/// 보관함이 비어 있어도 보인다 — 앞으로 올릴 사진에 대한 설정이다.
class _GalleryCopyRow extends StatefulWidget {
  const _GalleryCopyRow();

  @override
  State<_GalleryCopyRow> createState() => _GalleryCopyRowState();
}

class _GalleryCopyRowState extends State<_GalleryCopyRow> {
  static const _setting = GalleryCopySetting();

  /// 읽기 전에는 null (스위치를 잠근다).
  bool? _on;

  @override
  void initState() {
    super.initState();
    _setting.isEnabled().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  Future<void> _set(bool v) async {
    setState(() => _on = v);
    await _setting.setEnabled(v);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl, AppSpacing.md, AppSpacing.xl, 0),
      child: AppListGroup(children: [
        AppListRow(
          label: '갤러리에 사본 저장',
          subtitle: '올린 조과 사진을 워터마크와 함께 갤러리에 저장해요',
          trailing: Switch(
            value: _on ?? true,
            onChanged: _on == null ? null : _set,
          ),
        ),
      ]),
    );
  }
}

/// 같은 대상으로 들어갈 사진들.
class _Group {
  _Group(this.label);
  final String label;
  final items = <CatchBoxItem>[];

  List<CatchBoxItem> get drafts =>
      [for (final i in items) if (i.status == CatchBoxStatus.draft) i];
}

/// 대상별로 묶는다. 묶음 안은 찍은 순서(목록이 이미 그 순서다). 마감이
/// 있는 리그 묶음을 먼저, 개인 기록을 끝에 둔다.
List<_Group> _groupByTarget(List<CatchBoxItem> items) {
  final leagues = <String, _Group>{};
  _Group? personal;
  for (final i in items) {
    if (i.kind == CatchKind.personal) {
      (personal ??= _Group('개인 기록')).items.add(i);
    } else {
      leagues
          .putIfAbsent(i.leagueId ?? '', () => _Group(i.target.label))
          .items
          .add(i);
    }
  }
  return [...leagues.values, if (personal != null) personal];
}

class _BoxList extends ConsumerWidget {
  const _BoxList({required this.items, required this.sub});

  final List<CatchBoxItem> items;
  final Color sub;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = _groupByTarget(items);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xxxl),
      children: [
        AppCard(
          variant: AppCardVariant.inset,
          child: Row(children: [
            Icon(LucideIcons.info, size: AppIconSize.sm, color: sub),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text('앱을 지우면 올리지 않은 사진도 지워져요',
                  style: AppTextStyles.bodySm.copyWith(color: sub)),
            ),
          ]),
        ),
        for (final g in groups) ...[
          const SizedBox(height: AppSpacing.xxl),
          Row(children: [
            Expanded(
              child: AppSectionHeader(
                  title: g.label, value: '${g.items.length}장'),
            ),
            if (g.drafts.isNotEmpty) ...[
              const SizedBox(width: AppSpacing.md),
              AppButton(
                label: '입력하기',
                fullWidth: false,
                size: AppButtonSize.sm,
                variant: AppButtonVariant.secondary,
                onPressed: () => openCatchInput(context, g.drafts),
              ),
            ],
          ]),
          const SizedBox(height: AppSpacing.xs),
          for (final i in g.items) _BoxRow(item: i, sub: sub),
        ],
      ],
    );
  }
}

class _BoxRow extends ConsumerWidget {
  const _BoxRow({required this.item, required this.sub});

  final CatchBoxItem item;
  final Color sub;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: '보관함에서 지울까요?',
      content: '이 사진은 올라가지 않고 폰에서도 지워져요. 되돌릴 수 없어요.',
      confirmText: '지우기',
      confirmColor: AppColors.danger,
    );
    if (!ok) return;
    final deleted = await deleteCatchBoxItem(
      ref.read(catchBoxStoreProvider),
      ref.read(catchSubmitRepositoryProvider),
      item,
    );
    if (!deleted && context.mounted) {
      AppSnackBar.info(context, '올리는 중이라 지금은 지울 수 없어요');
    }
  }

  Future<void> _keepAsPersonal(BuildContext context, WidgetRef ref) async {
    final kept = await keepAsPersonal(ref.read(catchBoxStoreProvider), item);
    if (kept == null) return;
    unawaited(kickCatchBoxUpload(ref, userId: kept.userId, force: true));
    if (context.mounted) AppSnackBar.success(context, '개인 기록으로 올릴게요');
  }

  Future<void> _reopen(BuildContext context, WidgetRef ref) async {
    final reopened =
        await reopenForInput(ref.read(catchBoxStoreProvider), item);
    if (reopened == null || !context.mounted) return;
    await openCatchInput(context, [reopened]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reason = item.rejectReason;
    final rejected = item.status == CatchBoxStatus.rejected;
    final Widget? action;
    if (rejected &&
        (reason == CatchRejectReason.leagueClosed ||
            reason == CatchRejectReason.outsideWindow ||
            reason == CatchRejectReason.notParticipant)) {
      action = AppButton(
        label: '개인 기록으로 남기기',
        fullWidth: false,
        size: AppButtonSize.sm,
        variant: AppButtonVariant.secondary,
        onPressed: () => _keepAsPersonal(context, ref),
      );
    } else if (rejected && reason == CatchRejectReason.invalidInput) {
      action = AppButton(
        label: '입력',
        fullWidth: false,
        size: AppButtonSize.sm,
        variant: AppButtonVariant.secondary,
        onPressed: () => _reopen(context, ref),
      );
    } else {
      action = null;
    }

    final statusColor = switch (item.status) {
      CatchBoxStatus.draft => context.accentColor,
      CatchBoxStatus.rejected => AppColors.danger,
      _ => sub,
    };
    final time = DateFormat('M.d HH:mm').format(item.stamp.deviceTime);
    final draft = item.status == CatchBoxStatus.draft;

    final info = Row(children: [
      ClipRRect(
        borderRadius: AppRadius.brSm,
        child: CatchBoxPhoto(item: item, width: 56, height: 56),
      ),
      const SizedBox(width: AppSpacing.lg),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(catchBoxMeasureText(item), style: AppTextStyles.body),
            const SizedBox(height: AppSpacing.xxs),
            Text('$time · ${catchBoxStatusText(item)}',
                style: AppTextStyles.bodySm.copyWith(color: statusColor)),
          ],
        ),
      ),
      // 누르면 이 한 장의 입력 화면으로 간다 (목록 줄의 이동 표시와 같은 모양).
      if (draft)
        const Icon(
          LucideIcons.chevronRight,
          size: AppIconSize.sm,
          color: AppColors.textTertiary,
        ),
    ]);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(children: [
        Expanded(
          child: draft ? _OpenInputTap(item: item, child: info) : info,
        ),
        if (action != null) ...[
          const SizedBox(width: AppSpacing.md),
          action,
        ],
        // 올리는 중에는 지우지 않는다(업로드와 겹치면 글은 생기고 사진만
        // 지워질 수 있다).
        if (item.status != CatchBoxStatus.uploading) ...[
          const SizedBox(width: AppSpacing.xs),
          AppIconButton(
            icon: LucideIcons.trash2,
            size: AppIconButtonSize.sm,
            semanticLabel: '보관함에서 지우기',
            onTap: () => _delete(context, ref),
          ),
        ],
      ]),
    );
  }
}

/// 입력 필요 사진 줄: 누르면 그 한 장의 입력 화면을 연다 (2026-12-15).
///
/// 찍은 뒤 "길이 입력" 으로 여는 것과 같은 화면이다. 묶음의 "입력하기" 는
/// 그대로 여러 장을 한꺼번에 연다. 빠르게 두 번 눌러 같은 화면이 두 개
/// 열리지 않게, 열려 있는 동안에는 다시 열지 않는다.
class _OpenInputTap extends StatefulWidget {
  const _OpenInputTap({required this.item, required this.child});

  final CatchBoxItem item;
  final Widget child;

  @override
  State<_OpenInputTap> createState() => _OpenInputTapState();
}

class _OpenInputTapState extends State<_OpenInputTap> {
  bool _opening = false;

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    try {
      await openCatchInput(context, [widget.item]);
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => AppTappable(
        minHitSize: 0,
        radius: AppRadius.brSm,
        onTap: _open,
        child: widget.child,
      );
}

/// 보관함 항목의 측정값 한 줄.
String catchBoxMeasureText(CatchBoxItem item) {
  final weight = item.weight;
  final length = item.length;
  if (weight != null) return '${_num(weight)}g';
  if (length != null) return '${_num(length)}cm';
  if (item.status == CatchBoxStatus.draft) {
    return item.target.isWeightRule ? '무게 입력 전' : '길이 입력 전';
  }
  return '길이 없음';
}

String _num(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// 보관함 항목의 상태 문구 (계획 Task 10 표).
String catchBoxStatusText(CatchBoxItem item) {
  switch (item.status) {
    case CatchBoxStatus.draft:
      return '입력 필요';
    case CatchBoxStatus.queued:
      return '대기';
    case CatchBoxStatus.uploading:
      return '올리는 중';
    case CatchBoxStatus.failed:
      return item.rejectReason == CatchRejectReason.notStarted
          ? '리그 시작 전 · 시작되면 올라가요'
          : '실패 · 다시 시도할게요';
    case CatchBoxStatus.rejected:
      switch (item.rejectReason) {
        case CatchRejectReason.leagueClosed:
        case CatchRejectReason.outsideWindow:
          return '리그 마감이 지났어요';
        case CatchRejectReason.notParticipant:
          return '참가 승인된 리그가 아니에요';
        case CatchRejectReason.duplicatePhoto:
          return '이미 등록된 사진이에요';
        case CatchRejectReason.invalidInput:
          return item.target.isWeightRule
              ? '무게를 다시 입력해 주세요'
              : '길이를 다시 입력해 주세요';
        case CatchRejectReason.notStarted:
          return '리그 시작 전 · 시작되면 올라가요';
        case null:
          return '올리지 못했어요';
      }
  }
}
