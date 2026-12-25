import 'package:flutter/material.dart';
import '../core/widgets/app_svg.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/presentation/widgets/app_bottom_nav.dart';
import '../core/services/app_update_service.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_durations.dart';
import '../core/theme/app_elevation.dart';
import '../core/theme/app_icon_size.dart';
import '../core/theme/app_radius.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_text_styles.dart';
import '../core/widgets/app_action_sheet.dart';
import '../core/widgets/app_app_bar.dart';
import '../core/widgets/app_button.dart';
import '../core/widgets/app_card.dart';
import '../core/widgets/app_icon_button.dart';
import '../core/widgets/app_list_row.dart';
import '../core/widgets/app_section_header.dart';
import '../core/widgets/app_snack_bar.dart';
import '../core/widgets/app_text_field.dart';
import '../core/widgets/confirm_dialog.dart';
import '../core/widgets/danger_zone.dart';
import '../core/widgets/empty_state.dart';
import '../core/widgets/menu_item.dart';
import '../core/widgets/score_card.dart';
import '../core/widgets/slide_to_confirm.dart';
import '../core/widgets/stat_block.dart';
import '../core/widgets/status_dot.dart';
import '../core/widgets/tier_avatar.dart';
import '../core/widgets/update_dialog.dart';

/// 디자인 시스템 카탈로그. 토큰과 위젯을 눈으로 검증한다.
///
/// 새 위젯만 조합해서 만든다 — 카탈로그 자체가 위젯들이 서로 어울려
/// 쓰일 수 있다는 증명이다. 맨 아래 "개편 대기" 섹션만 아직 새 규칙을
/// 따르지 않는 기존 위젯의 시각 확인용이다.
class WidgetCatalogScreen extends StatefulWidget {
  const WidgetCatalogScreen({super.key});

  @override
  State<WidgetCatalogScreen> createState() => _WidgetCatalogScreenState();
}

class _WidgetCatalogScreenState extends State<WidgetCatalogScreen> {
  final _textCtrl = TextEditingController();

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: const AppAppBar(title: '위젯 카탈로그'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, AppSpacing.block),
        children: [
          _Section(title: '색 — surface 4단', children: [
            _SwatchWrap(items: const [
              _Swatch('bg', AppColors.bg),
              _Swatch('surface1', AppColors.surface1),
              _Swatch('surface2', AppColors.surface2),
              _Swatch('surface3', AppColors.surface3),
            ]),
          ]),
          _Section(title: '색 — text 3단 · accent', children: [
            _SwatchWrap(items: const [
              _Swatch('textPrimary', AppColors.textPrimary),
              _Swatch('textSecondary', AppColors.textSecondary),
              _Swatch('textTertiary', AppColors.textTertiary),
              _Swatch('accent', AppColors.accent),
              _Swatch('accentDim', AppColors.accentDim),
            ]),
          ]),
          _Section(title: '색 — semantic', children: [
            _SwatchWrap(items: const [
              _Swatch('danger (글자)', AppColors.danger),
              _Swatch('dangerSolid (면)', AppColors.dangerSolid),
              _Swatch('warning', AppColors.warning),
              _Swatch('success', AppColors.success),
              _Swatch('info', AppColors.info),
              _Swatch('live', AppColors.live),
              _Swatch('blind', AppColors.blind),
            ]),
          ]),
          _Section(title: '색 — tier 7 · medal 3', children: [
            _SwatchWrap(items: [
              for (var i = 0; i < AppColors.tierColors.length; i++)
                _Swatch(_tierNames[i], AppColors.tierColors[i]),
            ]),
            const SizedBox(height: AppSpacing.lg),
            _SwatchWrap(items: const [
              _Swatch('gold', AppColors.gold),
              _Swatch('silver', AppColors.silver),
              _Swatch('bronze', AppColors.bronze),
            ]),
          ]),
          _Section(title: '타이포 — 7단', children: [
            for (final e in _typeSteps)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${e.$1} · ${e.$2.fontSize!.toStringAsFixed(0)} / w${e.$2.fontWeight!.value}',
                      style: AppTextStyles.label
                          .copyWith(color: AppColors.textTertiary),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '낚시 대회 154마리',
                      style: e.$2.copyWith(color: AppColors.textPrimary),
                    ),
                  ],
                ),
              ),
          ]),
          _Section(title: 'radius — 5종', children: [
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.lg,
              children: const [
                _RadiusBox('sm 10', AppRadius.brSm),
                _RadiusBox('md 14', AppRadius.brMd),
                _RadiusBox('lg 18', AppRadius.brLg),
                _RadiusBox('xl 28', AppRadius.brXl),
                _RadiusBox('pill', AppRadius.brPill),
              ],
            ),
          ]),
          _Section(title: '아이콘 — 3종 + hero', children: [
            Wrap(
              spacing: AppSpacing.xxxl,
              runSpacing: AppSpacing.lg,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: const [
                _IconSample('sm 16', AppIconSize.sm),
                _IconSample('md 20', AppIconSize.md),
                _IconSample('lg 24', AppIconSize.lg),
                _IconSample('hero 48', AppIconSize.hero),
              ],
            ),
          ]),
          _Section(title: '그림자 · 모션', children: [
            Wrap(
              spacing: AppSpacing.xl,
              runSpacing: AppSpacing.lg,
              children: [
                _ShadowBox('modal', AppElevation.modal(AppColors.bg)),
                _ShadowBox('banner', AppElevation.banner(AppColors.bg)),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'instant ${AppDurations.instant.inMilliseconds}ms · '
              'fast ${AppDurations.fast.inMilliseconds}ms · '
              'normal ${AppDurations.normal.inMilliseconds}ms · '
              'slow ${AppDurations.slow.inMilliseconds}ms',
              style: AppTextStyles.bodySm
                  .copyWith(color: AppColors.textSecondary),
            ),
          ]),

          // ── 위젯 ────────────────────────────────────────
          _Section(title: 'AppButton — variant × size', children: [
            for (final size in AppButtonSize.values) ...[
              Text(
                'size ${size.name}',
                style: AppTextStyles.label
                    .copyWith(color: AppColors.textTertiary),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [
                  for (final v in _buttonVariants)
                    AppButton(
                        label: v.name,
                        size: size,
                        variant: v,
                        onPressed: () {}),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ]),
          _Section(title: 'AppButton — 상태', children: [
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [
                const AppButton(label: 'disabled', onPressed: null),
                AppButton(label: 'loading', loading: true, onPressed: () {}),
                AppButton(
                    label: '아이콘',
                    icon: LucideIcons.plus,
                    onPressed: () {}),
                AppButton(
                    label: '삭제',
                    icon: LucideIcons.trash2,
                    variant: AppButtonVariant.danger,
                    onPressed: () {}),
                AppButton(
                    label: 'Google로 계속하기',
                    leading: const AppSvg('assets/images/google_g.svg'),
                    variant: AppButtonVariant.secondary,
                    onPressed: () {}),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'fullWidth — 화면당 1개. 아래가 그 1개다.',
              style: AppTextStyles.bodySm
                  .copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(label: '대회 참가하기', fullWidth: true, onPressed: () {}),
          ]),
          _Section(title: 'AppIconButton — size × filled × badge', children: [
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.lg,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppIconButton(
                    icon: LucideIcons.bell,
                    semanticLabel: '알림 md',
                    onTap: () {}),
                AppIconButton(
                    icon: LucideIcons.bell,
                    semanticLabel: '알림 sm',
                    size: AppIconButtonSize.sm,
                    onTap: () {}),
                AppIconButton(
                    icon: LucideIcons.plus,
                    semanticLabel: '추가 filled',
                    filled: true,
                    onTap: () {}),
                AppIconButton(
                    icon: LucideIcons.plus,
                    semanticLabel: '추가 filled sm',
                    filled: true,
                    size: AppIconButtonSize.sm,
                    onTap: () {}),
                AppIconButton(
                    icon: LucideIcons.bell,
                    semanticLabel: '알림 badge',
                    badge: true,
                    onTap: () {}),
                AppIconButton(
                    icon: LucideIcons.bell,
                    semanticLabel: '알림 badge filled',
                    badge: true,
                    filled: true,
                    onTap: () {}),
                const AppIconButton(
                    icon: LucideIcons.bell,
                    semanticLabel: '알림 비활성',
                    onTap: null),
              ],
            ),
          ]),
          _Section(title: 'AppCard — 4 variant', children: [
            for (final v in const [
              AppCardVariant.plain,
              AppCardVariant.inset,
              AppCardVariant.accentEdge,
              AppCardVariant.dangerEdge,
            ]) ...[
              AppCard(
                variant: v,
                child: Text(
                  v.name,
                  style: AppTextStyles.body
                      .copyWith(color: AppColors.textPrimary),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            AppCard(
              onTap: () {},
              child: Text(
                'plain · onTap (눌러 보기)',
                style:
                    AppTextStyles.body.copyWith(color: AppColors.textPrimary),
              ),
            ),
          ]),
          _Section(title: 'AppListRow / AppListGroup', children: [
            AppListGroup(children: [
              AppListRow(label: '라벨만', onTap: () {}),
              AppListRow(label: '라벨 + 서브', subtitle: '보조 설명', onTap: () {}),
              AppListRow(label: '라벨 + 값', value: '12개', onTap: () {}),
              AppListRow(
                label: '라벨 + trailing',
                showChevron: false,
                trailing: const StatusDot(
                    label: '진행 중', status: StatusKind.success),
                onTap: () {},
              ),
            ]),
            const SizedBox(height: AppSpacing.lg),
            AppListGroup(children: [
              AppListRow(label: '탭 없음 (정보)', value: '1.0.3', showChevron: false),
              AppListRow(label: '로그아웃', danger: true, onTap: () {}),
            ]),
          ]),
          _Section(title: 'StatusDot — 4 status', children: [
            Wrap(
              spacing: AppSpacing.xl,
              runSpacing: AppSpacing.md,
              children: const [
                StatusDot(label: 'neutral'),
                StatusDot(label: 'success', status: StatusKind.success),
                StatusDot(label: 'warning', status: StatusKind.warning),
                StatusDot(label: 'danger', status: StatusKind.danger),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const SizedBox(
              width: 120,
              child: StatusDot(
                label: '아주 긴 상태 문구는 한 줄에서 잘린다',
                status: StatusKind.warning,
              ),
            ),
          ]),
          _Section(title: 'StatBlock — 3 emphasis, 비대칭 배치', children: [
            // Row + Expanded 로 균등분할하지 않는다. Wrap 은 좁은 화면에서
            // 줄바꿈하고, 블록마다 emphasis 가 달라 비대칭이 유지된다.
            Wrap(
              spacing: AppSpacing.xxxl,
              runSpacing: AppSpacing.xl,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: const [
                StatBlock(
                  value: '154',
                  unit: '마리',
                  label: '총 조과',
                  emphasis: StatEmphasis.primary,
                  valueColor: AppColors.accent,
                ),
                StatBlock(value: '12', label: '참가 대회'),
                StatBlock(
                    value: '3위',
                    label: '최고 순위',
                    emphasis: StatEmphasis.tertiary),
              ],
            ),
          ]),
          _Section(title: 'AppSectionHeader', children: [
            const AppSectionHeader(title: '내 대회'),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: '진행 중', value: '3'),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: 'micro 라벨', micro: true),
          ]),
          _Section(title: 'DangerZone — 2개 액션', children: [
            DangerZone(
              topSpacing: AppSpacing.lg,
              actions: [
                DangerAction(
                  label: '대회 삭제',
                  description: '기록과 순위가 모두 사라져요',
                  onTap: () {},
                ),
                DangerAction(
                  label: '참가 취소',
                  description: '제출한 조과는 유지돼요',
                  onTap: () {},
                ),
              ],
            ),
          ]),
          _Section(title: 'AppAppBar — 타이틀 / 액션 / 탭', children: [
            const _BarDemo(child: AppAppBar(title: '타이틀만', showBack: false)),
            const SizedBox(height: AppSpacing.md),
            _BarDemo(
              child: AppAppBar(
                title: '액션 2개',
                showBack: false,
                actions: [
                  AppIconButton(
                      icon: LucideIcons.search,
                      semanticLabel: '검색',
                      onTap: () {}),
                  AppIconButton(
                      icon: LucideIcons.bell,
                      semanticLabel: '알림',
                      badge: true,
                      onTap: () {}),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const _BarDemo(
              height: 96,
              child: DefaultTabController(
                length: 3,
                child: AppAppBar(
                  title: 'bottom TabBar',
                  showBack: false,
                  bottom: TabBar(tabs: [
                    Tab(text: '전체'),
                    Tab(text: '진행'),
                    Tab(text: '종료'),
                  ]),
                ),
              ),
            ),
          ]),
          _Section(title: 'AppBottomNav — 활성 탭별', children: [
            for (final i in [0, 1, 3, 4])
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: SizedBox(
                  height: AppBottomNav.navBarHeight + AppBottomNav.fabSize,
                  child: AppBottomNav(
                    activeIndex: i,
                    onTabTap: (_) {},
                    onCenterTap: () {},
                  ),
                ),
              ),
          ]),

          // ── 개편 대기 ───────────────────────────────────
          _Section(title: '개편 대기 — 아직 새 규칙을 따르지 않는 위젯', children: [
            AppTextField(
                label: '텍스트 필드', hint: '입력하세요', controller: _textCtrl),
            const SizedBox(height: AppSpacing.xl),
            // 측정값 칸: 큰 숫자 + 칸 안 단위 (조과 입력, 2026-12-15).
            const AppTextField(
              label: '측정값 — xl + 단위',
              hint: '0.0',
              size: AppTextFieldSize.xl,
              unit: 'cm',
            ),
            const SizedBox(height: AppSpacing.md),
            const AppTextField(
                hint: '무게', size: AppTextFieldSize.lg, unit: 'g'),
            const SizedBox(height: AppSpacing.md),
            const AppTextField(hint: '길이', unit: 'cm'),
            const SizedBox(height: AppSpacing.md),
            // 보여 주기만 하는 칸: 리그 조과의 찍은 곳 (2026-12-25).
            const AppTextField(
              label: '보여 주기만 — readOnly',
              initialValue: '충북 진천군 백곡면',
              readOnly: true,
              prefixIcon: Icon(LucideIcons.mapPin, size: AppIconSize.md),
              suffixIcon: Icon(LucideIcons.lock, size: AppIconSize.sm),
            ),
            const SizedBox(height: AppSpacing.xl),
            ScoreCard(
              label: '개인 기록 점수',
              icon: LucideIcons.fish,
              score: 850,
              isDark: true,
              accent: AppColors.accent,
            ),
            const SizedBox(height: AppSpacing.md),
            ScoreCard(
              label: '레전드 티어',
              icon: LucideIcons.award,
              score: 21000,
              isDark: true,
              accent: AppColors.accent,
            ),
            const SizedBox(height: AppSpacing.xl),
            const SizedBox(
              height: 160,
              child: EmptyState(
                icon: LucideIcons.shoppingBag,
                message: '아직 게시물이 없어요',
                subMessage: '첫 번째 조과를 기록해보세요',
                subColor: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            // icon 을 생략하면 NAKSTAR 워드마크가 들어간다.
            const SizedBox(
              height: 160,
              child: EmptyState(
                message: '아직 참가자가 없습니다',
                subColor: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: const [
                TierAvatar(
                    username: 'M', score: 6000, radius: 28, isDark: true),
                TierAvatar(
                    username: 'L', score: 12000, radius: 28, isDark: true),
                TierAvatar(
                    username: 'G', score: 21000, radius: 28, isDark: true),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            SlideToConfirm(
              label: '밀어서 확인',
              color: AppColors.danger,
              onConfirmed: () => AppSnackBar.success(context, '확인됐어요!'),
            ),
            const SizedBox(height: AppSpacing.xl),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [
                AppButton(
                  label: 'success',
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => AppSnackBar.success(context, '완료됐어요'),
                ),
                AppButton(
                  label: 'error',
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => AppSnackBar.error(context, '문제가 생겼어요'),
                ),
                AppButton(
                  label: 'ConfirmDialog',
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => showConfirmDialog(
                    context,
                    title: '정말 삭제하시겠어요?',
                    content: '삭제하면 복구할 수 없어요.',
                    confirmText: '삭제',
                    confirmColor: AppColors.danger,
                    icon: LucideIcons.trash2,
                  ),
                ),
                AppButton(
                  label: '삭제 시트',
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => showDeleteConfirmSheet(
                    context,
                    title: '게시물 삭제',
                    content: '이 게시물을 삭제하면 복구할 수 없어요.',
                    onConfirmed: () {},
                  ),
                ),
                AppButton(
                  label: '옵션 시트',
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => showAppActionSheet(
                    context,
                    items: [
                      AppMenuItem(
                        icon: LucideIcons.pencil,
                        label: '수정하기',
                        onTap: () => Navigator.pop(context),
                      ),
                      AppMenuItem(
                        icon: LucideIcons.trash2,
                        label: '삭제하기',
                        destructive: true,
                        onTap: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                AppButton(
                  label: 'UpdateDialog',
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => showUpdateDialog(
                    context,
                    const AppVersionInfo(
                      version: '1.1.0',
                      buildNumber: 60,
                      currentBuildNumber: 52,
                      releaseNotes: '• 버그 수정 및 성능 개선',
                      forceUpdate: false,
                    ),
                    AppUpdateService(Supabase.instance.client),
                  ),
                ),
              ],
            ),
          ]),
        ],
      ),
    );
  }
}

const _tierNames = [
  'rookie',
  'angler',
  'pro',
  'diamond',
  'master',
  'grandmaster',
  'legend',
];

const _typeSteps = <(String, TextStyle)>[
  ('display', AppTextStyles.display),
  ('h1', AppTextStyles.h1),
  ('h2', AppTextStyles.h2),
  ('h3', AppTextStyles.h3),
  ('body', AppTextStyles.body),
  ('bodySm', AppTextStyles.bodySm),
  ('label', AppTextStyles.label),
];

const _buttonVariants = [
  AppButtonVariant.primary,
  AppButtonVariant.secondary,
  AppButtonVariant.quiet,
  AppButtonVariant.danger,
  AppButtonVariant.dangerSolid,
];

/// 섹션 하나. [AppSectionHeader] 로 구분하고 [AppSpacing.section] 만큼 띄운다.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionHeader(title: title),
          const SizedBox(height: AppSpacing.lg),
          ...children,
        ],
      ),
    );
  }
}

class _Swatch {
  const _Swatch(this.name, this.color);
  final String name;
  final Color color;
}

class _SwatchWrap extends StatelessWidget {
  const _SwatchWrap({required this.items});
  final List<_Swatch> items;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: [
        for (final s in items)
          SizedBox(
            width: 96,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 테두리 없이 면 하나로 보여준다. bg 처럼 배경과 같은 색은
                // 구분이 안 되므로 surface1 판 위에 올린다.
                DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AppColors.surface1,
                    borderRadius: AppRadius.brSm,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    child: SizedBox(
                      height: 40,
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: s.color,
                          borderRadius: AppRadius.brSm,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  s.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySm
                      .copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RadiusBox extends StatelessWidget {
  const _RadiusBox(this.label, this.radius);
  final String label;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface3,
            borderRadius: radius,
          ),
          child: const SizedBox(width: 56, height: 56),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(label,
            style: AppTextStyles.bodySm
                .copyWith(color: AppColors.textSecondary)),
      ],
    );
  }
}

class _IconSample extends StatelessWidget {
  const _IconSample(this.label, this.size);
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(LucideIcons.fish, size: size, color: AppColors.textPrimary),
        const SizedBox(height: AppSpacing.xs),
        Text(label,
            style: AppTextStyles.bodySm
                .copyWith(color: AppColors.textSecondary)),
      ],
    );
  }
}

class _ShadowBox extends StatelessWidget {
  const _ShadowBox(this.label, this.shadows);
  final String label;
  final List<BoxShadow> shadows;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: AppRadius.brMd,
        boxShadow: shadows,
      ),
      child: SizedBox(
        width: 120,
        height: 64,
        child: Center(
          child: Text(label,
              style: AppTextStyles.bodySm
                  .copyWith(color: AppColors.textSecondary)),
        ),
      ),
    );
  }
}

/// AppBar 는 Scaffold 밖에서 높이가 풀리므로 고정 높이 박스에 담아 보여준다.
class _BarDemo extends StatelessWidget {
  const _BarDemo({required this.child, this.height = 56});
  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadius.brSm,
      child: SizedBox(height: height, child: child),
    );
  }
}
