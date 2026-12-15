import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/services/catch_camera_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icon_size.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_app_bar.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/app_list_row.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/app_tappable.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/status_dot.dart';
import '../data/catch_box_actions.dart';
import '../data/catch_box_item.dart';
import '../data/catch_box_providers.dart';
import '../data/gallery_copy.dart';
import 'capture_flow.dart';
import 'widgets/catch_box_photo.dart';
import 'widgets/catch_input_parts.dart';

/// 보관함: 낚스타 카메라로 찍고 아직 올라가지 않은 조과 사진들.
///
/// 인터넷 없이도 열린다. 대상(리그 / 개인 기록)별로 묶어 보여 주고, 입력·
/// 다시 보내기·개인 기록으로 옮기기·지우기를 여기서 한다. 지우기는 위
/// 오른쪽 '편집'을 눌러야 나온다 (2026-12-15 정리).
class CatchBoxScreen extends ConsumerStatefulWidget {
  const CatchBoxScreen({super.key});

  @override
  ConsumerState<CatchBoxScreen> createState() => _CatchBoxScreenState();
}

class _CatchBoxScreenState extends ConsumerState<CatchBoxScreen> {
  bool _uploading = false;

  /// 편집 중이면 줄마다 휴지통이 보이고, 줄을 눌러도 입력 화면을 열지 않는다.
  bool _editing = false;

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
    // 편집 중에 사진이 다 없어지면 편집을 끝낸다. 다시 생겨도 편집이 아닌 채로.
    ref.listen(catchBoxItemsProvider, (_, next) {
      final empty = (next.valueOrNull ?? const <CatchBoxItem>[]).isEmpty;
      if (empty && _editing) setState(() => _editing = false);
    });
    final items = ref.watch(catchBoxItemsProvider);
    final list = items.valueOrNull ?? const <CatchBoxItem>[];
    // 지금 올리기 버튼을 켜는 기준과 같다: 대기·실패·올리는 중.
    final sendable = list
        .where((i) =>
            i.status == CatchBoxStatus.queued ||
            i.status == CatchBoxStatus.failed ||
            i.status == CatchBoxStatus.uploading)
        .length;
    final editing = _editing && list.isNotEmpty;

    return Scaffold(
      appBar: AppAppBar(
        title: '보관함',
        actions: [
          if (list.isNotEmpty)
            AppButton(
              label: editing ? '완료' : '편집',
              fullWidth: false,
              size: AppButtonSize.sm,
              variant: AppButtonVariant.quiet,
              onPressed: () => setState(() => _editing = !editing),
            ),
        ],
      ),
      body: items.when(
        loading: () => const SizedBox.shrink(),
        error: (_, __) => const _EmptyBody(
          message: '보관함을 읽지 못했어요',
          subMessage: '앱을 다시 열어 주세요',
        ),
        data: (all) => all.isEmpty
            ? const _EmptyBody(
                message: '보관함이 비어 있어요',
                subMessage: '낚스타 카메라로 찍은 조과는 올라가기 전까지 여기 있어요',
              )
            : _BoxList(items: all, editing: editing),
      ),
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
                label: sendable == 0 ? '지금 올리기' : '$sendable장 지금 올리기',
                fullWidth: true,
                loading: _uploading,
                onPressed: sendable > 0 ? _uploadNow : null,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 비었거나 읽지 못했을 때. 맨 아래 스위치·안내는 그대로 보인다 — 앞으로
/// 올릴 사진에 대한 설정이다.
class _EmptyBody extends StatelessWidget {
  const _EmptyBody({required this.message, required this.subMessage});

  final String message;
  final String subMessage;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Expanded(
        child: EmptyState(
          icon: LucideIcons.inbox,
          message: message,
          subMessage: subMessage,
          subColor: AppColors.textSecondary,
        ),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(
            AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.md),
        child: _BoxFooter(),
      ),
    ]);
  }
}

/// 목록 맨 아래: 갤러리 사본 스위치 + 앱을 지우면 사라진다는 안내.
/// (2026-12-15 사용자 결정: 처음 설계 §6-1 의 맨 위에서 내림.)
class _BoxFooter extends StatelessWidget {
  const _BoxFooter();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _GalleryCopyRow(),
        const SizedBox(height: AppSpacing.md),
        // 목록 줄 글자와 줄을 맞춘다.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Text(
            '앱을 지우면 아직 안 올라간 사진도 함께 지워져요',
            style: AppTextStyles.bodySm.copyWith(color: AppColors.textTertiary),
          ),
        ),
      ],
    );
  }
}

/// "갤러리에 사본 저장" 스위치 (스펙 §6-1). 기본은 켜짐.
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
    return AppListGroup(children: [
      AppListRow(
        label: '갤러리에 사본 저장',
        subtitle: '올린 사진을 워터마크와 함께 저장해요',
        trailing: Switch(
          value: _on ?? true,
          onChanged: _on == null ? null : _set,
        ),
      ),
    ]);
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

class _BoxList extends StatelessWidget {
  const _BoxList({required this.items, required this.editing});

  final List<CatchBoxItem> items;
  final bool editing;

  @override
  Widget build(BuildContext context) {
    final groups = _groupByTarget(items);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xxxl),
      children: [
        for (final (n, g) in groups.indexed) ...[
          if (n > 0) const SizedBox(height: AppSpacing.section),
          // 높이를 작은 버튼(32)에 맞춰 둔다. '모두 입력'이 있는 묶음과 없는
          // 묶음의 제목 줄 높이가 같아야 목록이 들쭉날쭉하지 않다.
          SizedBox(
            height: AppSpacing.huge,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: AppSectionHeader(
                      title: g.label, value: '${g.items.length}장'),
                ),
                if (g.drafts.length >= 2 && !editing) ...[
                  const SizedBox(width: AppSpacing.md),
                  AppButton(
                    label: '모두 입력',
                    fullWidth: false,
                    size: AppButtonSize.sm,
                    variant: AppButtonVariant.quiet,
                    onPressed: () => openCatchInput(context, g.drafts),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppListGroup(children: [
            for (final i in g.items) _BoxRow(item: i, editing: editing),
          ]),
        ],
        const SizedBox(height: AppSpacing.section),
        const _BoxFooter(),
      ],
    );
  }
}

class _BoxRow extends ConsumerWidget {
  const _BoxRow({required this.item, required this.editing});

  final CatchBoxItem item;
  final bool editing;

  static const double _thumb = 52;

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
    if (editing) {
      action = null; // 편집 중에는 버튼 대신 휴지통
    } else if (rejected &&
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
        label: '다시 입력',
        fullWidth: false,
        size: AppButtonSize.sm,
        variant: AppButtonVariant.secondary,
        onPressed: () => _reopen(context, ref),
      );
    } else {
      action = null;
    }

    final draft = item.status == CatchBoxStatus.draft;
    final status = catchBoxStatus(item);
    // 올리는 중에는 지우지 않는다(업로드와 겹치면 글은 생기고 사진만
    // 지워질 수 있다).
    final deletable = editing && item.status != CatchBoxStatus.uploading;

    final row = Padding(
      padding: AppSpacing.listRow,
      // 아래 버튼이 붙은 줄은 사진을 글 첫 줄에 맞춘다(가운데면 사진이 버튼
      // 쪽으로 내려가 떠 보인다).
      child: Row(
        crossAxisAlignment: action != null
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: AppRadius.brSm,
            child: CatchBoxPhoto(item: item, width: _thumb, height: _thumb),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  catchBoxMeasureText(item),
                  style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                // 입력 전은 찍은 시각만(점 없음). 나머지는 점 색 + 중성 글씨.
                if (draft)
                  Text(status.text,
                      style: AppTextStyles.bodySm
                          .copyWith(color: AppColors.textSecondary))
                else
                  StatusDot(label: status.text, status: status.kind),
                if (action != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  action,
                ],
              ],
            ),
          ),
          if (deletable) ...[
            const SizedBox(width: AppSpacing.md),
            AppIconButton(
              icon: LucideIcons.trash2,
              size: AppIconButtonSize.sm,
              color: AppColors.textSecondary,
              semanticLabel: '보관함에서 지우기',
              onTap: () => _delete(context, ref),
            ),
          ] else if (draft && !editing) ...[
            // 누르면 이 한 장의 입력 화면으로 간다 (목록 줄의 이동 표시와 같은 모양).
            const SizedBox(width: AppSpacing.md),
            const Icon(
              LucideIcons.chevronRight,
              size: AppIconSize.sm,
              color: AppColors.textTertiary,
            ),
          ],
        ],
      ),
    );

    // 입력 전 줄은 누르면 그 한 장 입력. 편집 중에는 열지 않는다.
    return draft && !editing ? _OpenInputTap(item: item, child: row) : row;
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
        onTap: _open,
        child: widget.child,
      );
}

/// 보관함 항목의 측정값 한 줄. 입력 전이면 무엇을 넣어야 하는지.
String catchBoxMeasureText(CatchBoxItem item) {
  final weight = item.weight;
  final length = item.length;
  if (weight != null) return '${_num(weight)}g';
  if (length != null) return '${_num(length)}cm';
  if (item.status == CatchBoxStatus.draft) {
    return item.target.isWeightRule ? '무게 입력 필요' : '길이 입력 필요';
  }
  return '길이 없음';
}

String _num(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// 보관함 항목 둘째 줄의 문구와 점 색 (2026-12-15 정리, 스펙 "보관함").
///
/// 입력 전은 찍은 시각만 쓴다(점을 그리지 않는다). 시작 전 리그는 노랑 —
/// 거절이 아니라 시작되면 올라간다.
({String text, StatusKind kind}) catchBoxStatus(CatchBoxItem item) {
  final time = catchShotTime(item);
  switch (item.status) {
    case CatchBoxStatus.draft:
      return (text: time, kind: StatusKind.neutral);
    case CatchBoxStatus.queued:
      return (text: '올리기 대기 · $time', kind: StatusKind.neutral);
    case CatchBoxStatus.uploading:
      return (text: '올리는 중', kind: StatusKind.success);
    case CatchBoxStatus.failed:
      return item.rejectReason == CatchRejectReason.notStarted
          ? (text: '리그가 시작되면 올라가요', kind: StatusKind.warning)
          : (text: '다시 시도할게요 · $time', kind: StatusKind.warning);
    case CatchBoxStatus.rejected:
      final reason = item.rejectReason;
      if (reason == CatchRejectReason.notStarted) {
        return (text: '리그가 시작되면 올라가요', kind: StatusKind.warning);
      }
      final text = switch (reason) {
        CatchRejectReason.leagueClosed ||
        CatchRejectReason.outsideWindow =>
          '리그 마감이 지났어요',
        CatchRejectReason.notParticipant => '참가 승인된 리그가 아니에요',
        CatchRejectReason.duplicatePhoto => '이미 올린 사진이에요',
        CatchRejectReason.invalidInput => item.target.isWeightRule
            ? '무게를 다시 입력해 주세요'
            : '길이를 다시 입력해 주세요',
        CatchRejectReason.notStarted || null => '올리지 못했어요',
      };
      return (text: text, kind: StatusKind.danger);
  }
}
