import 'package:flutter/material.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/tier_avatar.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_card.dart';
import '../../data/ranking_repository.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../verification/data/verification_repository.dart';
import '../../../verification/presentation/screens/verification_tab.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';

class RankingScreen extends ConsumerStatefulWidget {
  const RankingScreen({super.key});

  @override
  ConsumerState<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends ConsumerState<RankingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  int _selectedYear = DateTime.now().year;

  static final _selectableYears = List.generate(
    DateTime.now().year - 2024,
    (i) => DateTime.now().year - i,
  );

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppAppBar(
        title: '랭킹',
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Consumer(
            builder: (context, ref, _) {
              final pendingCount = ref
                  .watch(myPendingVerificationsProvider)
                  .whenOrNull(data: (list) => list.length) ?? 0;
              return TabBar(
                controller: _tab,
                tabs: [
                  const Tab(text: '개인'),
                  const Tab(text: '리그'),
                  Tab(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('인증'),
                        if (pendingCount > 0) ...[
                          const SizedBox(width: 4),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AppColors.danger,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          _PersonalScoreTab(
            isDark: context.isDark,
            accent: context.accentColor,
            selectedYear: _selectedYear,
            selectableYears: _selectableYears,
            onYearChanged: (y) => setState(() => _selectedYear = y),
          ),
          _LeagueScoreTab(
            isDark: context.isDark,
            accent: context.accentColor,
            selectedYear: _selectedYear,
            selectableYears: _selectableYears,
            onYearChanged: (y) => setState(() => _selectedYear = y),
          ),
          const VerificationTab(),
        ],
      ),
    );
  }
}

// ── 리그 점수 탭 ─────────────────────────────────────────
class _LeagueScoreTab extends ConsumerWidget {
  const _LeagueScoreTab({
    required this.isDark,
    required this.accent,
    required this.selectedYear,
    required this.selectableYears,
    required this.onYearChanged,
  });
  final bool isDark;
  final Color accent;
  final int selectedYear;
  final List<int> selectableYears;
  final ValueChanged<int> onYearChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final myId = ref.watch(currentUserProvider.select((u) => u?.id));

    return ref.watch(leagueScoreRankingProvider(selectedYear)).when(
      data: (entries) {
        if (entries.isEmpty) {
          return Column(
            children: [
              const SizedBox(height: 16),
              _SeasonDropdown(
                selectedYear: selectedYear,
                selectableYears: selectableYears,
                accent: accent,
                isDark: isDark,
                onChanged: onYearChanged,
              ),
              Expanded(
                child: Center(
                  child: Text('$selectedYear 시즌 리그 점수 기록이 없습니다', style: TextStyle(color: sub)),
                ),
              ),
            ],
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(leagueScoreRankingProvider(selectedYear)),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _SeasonDropdown(
                selectedYear: selectedYear,
                selectableYears: selectableYears,
                accent: accent,
                isDark: isDark,
                onChanged: onYearChanged,
              ),
              const SizedBox(height: 20),
              _ScorePodium(entries: entries.take(3).toList(), isDark: isDark),
              const SizedBox(height: 16),
              ...entries.skip(3).toList().asMap().entries.map((e) => _ScoreRankRow(
                    entry: e.value,
                    rank: e.key + 4,
                    isDark: isDark,
                    accent: accent,
                    sub: sub,
                    isMe: e.value.userId == myId,
                  )),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(loadErrorText(e, subject: '랭킹').title, style: TextStyle(color: sub))),
    );
  }
}

// ── 개인 점수 탭 ─────────────────────────────────────────
class _PersonalScoreTab extends ConsumerWidget {
  const _PersonalScoreTab({
    required this.isDark,
    required this.accent,
    required this.selectedYear,
    required this.selectableYears,
    required this.onYearChanged,
  });
  final bool isDark;
  final Color accent;
  final int selectedYear;
  final List<int> selectableYears;
  final ValueChanged<int> onYearChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final myId = ref.watch(currentUserProvider.select((u) => u?.id));

    return ref.watch(personalScoreRankingProvider(selectedYear)).when(
      data: (entries) {
        if (entries.isEmpty) {
          return Column(
            children: [
              const SizedBox(height: 16),
              _SeasonDropdown(
                selectedYear: selectedYear,
                selectableYears: selectableYears,
                accent: accent,
                isDark: isDark,
                onChanged: onYearChanged,
              ),
              Expanded(
                child: Center(
                  child: Text('$selectedYear 시즌 개인 기록 점수가 없습니다', style: TextStyle(color: sub)),
                ),
              ),
            ],
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(personalScoreRankingProvider(selectedYear)),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _SeasonDropdown(
                selectedYear: selectedYear,
                selectableYears: selectableYears,
                accent: accent,
                isDark: isDark,
                onChanged: onYearChanged,
              ),
              const SizedBox(height: 20),
              _ScorePodium(entries: entries.take(3).toList(), isDark: isDark),
              const SizedBox(height: 16),
              ...entries.skip(3).toList().asMap().entries.map((e) => _ScoreRankRow(
                    entry: e.value,
                    rank: e.key + 4,
                    isDark: isDark,
                    accent: accent,
                    sub: sub,
                    isMe: e.value.userId == myId,
                  )),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(loadErrorText(e, subject: '랭킹').title, style: TextStyle(color: sub))),
    );
  }
}

// ── 시즌 드롭박스 ─────────────────────────────────────────
class _SeasonDropdown extends StatelessWidget {
  const _SeasonDropdown({
    required this.selectedYear,
    required this.selectableYears,
    required this.accent,
    required this.isDark,
    required this.onChanged,
  });
  final int selectedYear;
  final List<int> selectableYears;
  final Color accent;
  final bool isDark;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.1),
          borderRadius: AppRadius.brLg,
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            value: selectedYear,
            isDense: true,
            icon: Icon(LucideIcons.chevronDown, size: AppIconSize.sm, color: accent),
            dropdownColor: isDark ? AppColors.surface1 : AppColors.lightSurface,
            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: accent),
            items: selectableYears.map((y) => DropdownMenuItem(
              value: y,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(LucideIcons.calendar, size: AppIconSize.xs, color: accent),
                const SizedBox(width: 6),
                Text('$y 시즌'),
              ]),
            )).toList(),
            onChanged: (y) { if (y != null) onChanged(y); },
          ),
        ),
      ),
    );
  }
}

// ── 포디움 ───────────────────────────────────────────────
/// 1·2·3위 — 앞으로 나온 카드 하나와 뒤에 깔린 두 장.
///
/// 포디움 막대를 버린 이유: 빈 막대가 화면의 절반을 먹으면서 전하는 건
/// "N위" 넉 자뿐이었다. 대신 **깊이**로 등수를 말한다 — 1위는 크고 앞에,
/// 2·3위는 작고 뒤에 반쯤 가려서.
///
/// 역할을 섞지 않는다:
///   · 아바타 **테두리** = 티어 (마스터 5000점부터 그라데이션이 돈다)
///   · 카드 **면 색**   = 등수 (금·은·동)
/// 둘을 한 자리에 겹치면 공들여 만든 티어 링이 등수 표시로 읽힌다.
class _ScorePodium extends StatelessWidget {
  const _ScorePodium({required this.entries, required this.isDark});
  final List<ScoreRankingEntry> entries;
  final bool isDark;

  // 높이를 직접 준다. Stack 은 Positioned 자식을 높이 계산에 넣지 않아서,
  // 바깥이 높이를 안 정하면 뒤 카드의 아래쪽(점수 줄)이 잘린다.
  static const double _firstH = 240;
  static const double _sideH = 192;
  static const double _sideTop = 40;
  static const double _stackH = _firstH;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox();

    final medals = [AppColors.gold, AppColors.silver, AppColors.bronze];

    return SizedBox(
      // 폭을 꽉 채워야 한다. Positioned 자식만 있는 Stack 은 제 크기를
      // 0 으로 잡아서, 폭을 안 주면 카드 세 장이 0 폭 상자를 기준으로
      // 놓인다 — 겹침도 위치도 전부 틀어진다. 실제로 그렇게 깨져 있었다.
      width: double.infinity,
      height: _stackH,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          // 폭의 합이 1을 넘는 만큼 1위가 양옆을 덮는다.
          // 0.455 + 0.395 × 2 = 1.245
          final firstW = w * 0.455;
          final sideW = w * 0.395;
          // 1위가 옆 카드를 덮는 폭. 그만큼 옆 카드의 내용을 바깥으로
          // 민다. 다만 덮인 만큼 다 밀면 남는 폭이 74px 밖에 안 돼 이름이
          // 끼이므로 절반만 민다 — 아바타 가장자리가 조금 물리는 편이
          // 오히려 '뒤에 있다' 로 읽힌다.
          final covered = (sideW - (w - firstW) / 2) * 0.55;

          final children = <Widget>[];

          // 뒤 → 앞. 1위를 마지막에 그려야 위로 올라온다.
          if (entries.length > 1) {
            children.add(Positioned(
              left: 0,
              top: _sideTop,
              width: sideW,
              height: _sideH,
              child: _PodiumCard(
                entry: entries[1],
                rank: 2,
                medal: medals[1],
                isDark: isDark,
                isFirst: false,
                coveredInset: EdgeInsets.only(right: covered),
              ),
            ));
          }
          if (entries.length > 2) {
            children.add(Positioned(
              right: 0,
              top: _sideTop,
              width: sideW,
              height: _sideH,
              child: _PodiumCard(
                entry: entries[2],
                rank: 3,
                medal: medals[2],
                isDark: isDark,
                isFirst: false,
                coveredInset: EdgeInsets.only(left: covered),
              ),
            ));
          }
          children.add(Positioned(
            left: (w - firstW) / 2,
            top: 0,
            width: firstW,
            height: _firstH,
            child: _PodiumCard(
              entry: entries[0],
              rank: 1,
              medal: medals[0],
              isDark: isDark,
              isFirst: true,
            ),
          ));

          return SizedBox(
            width: w,
            height: _stackH,
            child: Stack(clipBehavior: Clip.none, children: children),
          );
        },
      ),
    );
  }
}

/// 포디움 한 칸. 랭킹 화면에서만 쓰는 화면 전용 위젯이다.
///
/// 공통 `AppCard` 를 쓰지 않는다. 공통 카드는 면 하나로만 그리고 틴트도
/// 그림자도 일부러 안 그린다. 여기서는 **금·은·동 면이 등수 그 자체**이고,
/// 1위가 앞으로 나와 보이려면 그림자가 필요하다. 카드 세 장짜리 장식
/// 요소에 한해 그 규칙에서 벗어난다.
class _PodiumCard extends StatelessWidget {
  const _PodiumCard({
    required this.entry,
    required this.rank,
    required this.medal,
    required this.isDark,
    required this.isFirst,
    this.coveredInset = EdgeInsets.zero,
  });

  final ScoreRankingEntry entry;
  final int rank;
  final Color medal;
  final bool isDark, isFirst;

  /// 1위 카드에 가려지는 쪽의 여백. 그만큼 내용을 바깥으로 민다.
  final EdgeInsets coveredInset;

  static const _labels = ['1ST', '2ND', '3RD'];

  @override
  Widget build(BuildContext context) {
    final face = isDark ? AppColors.surface1 : AppColors.lightSurface;
    final radius = isFirst ? AppRadius.brXl : AppRadius.brLg;

    Color blend(double a) =>
        Color.alphaBlend(medal.withValues(alpha: a), face);

    // 면. 1위는 위가 진한 금색에서 아래로 빠지고, 2·3위는 은·동이 옅게.
    final surface = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isFirst
          ? [
              blend(isDark ? 0.30 : 0.20),
              blend(isDark ? 0.12 : 0.09),
              blend(isDark ? 0.04 : 0.04),
            ]
          : [
              // 라이트에서는 흰 면 위라 같은 알파가 훨씬 옅게 보인다.
              blend(isDark ? 0.20 : 0.22),
              blend(isDark ? 0.07 : 0.09),
            ],
      stops: isFirst ? const [0, 0.45, 1] : null,
    );

    // 비스듬히 지나가는 **좁은** 섬광 한 줄. 넓게 번지는 광택은 뿌옇기만
    // 하고 화려해지지 않는다 — 금속이 번쩍여 보이는 건 밝은 띠가 좁고
    // 가장자리가 분명할 때다.
    final sheen = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        medal.withValues(alpha: 0),
        AppColors.textPrimary.withValues(alpha: isFirst ? 0.16 : 0.08),
        medal.withValues(alpha: 0),
      ],
      stops: const [0.18, 0.30, 0.44],
    );

    final card = DecoratedBox(
      // 그림자는 바깥 상자에 둔다. ClipRRect 안에 두면 잘려서 안 보인다.
      decoration: BoxDecoration(
        borderRadius: radius,
        // 넓게 번지는 금색 후광은 뺐다 — 화면만 뿌옇게 만들고 1위가
        // 또렷해지지도 않았다. 깊이는 검은 그림자 하나로 충분하다.
        boxShadow: isFirst
            ? [
                BoxShadow(
                  color: AppColors.bg.withValues(alpha: isDark ? 0.66 : 0.22),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: surface,
            // 1px 금속 테두리. 화려함은 또렷한 가장자리에서 나온다 —
            // 면만 칠하면 아무리 진해도 뭉개져 보인다. phase6 는 테두리를
            // 기본적으로 지우지만, 여기서는 선이 곧 금·은·동이다.
            border: Border.all(
              color: medal.withValues(alpha: isFirst ? 0.62 : 0.40),
              width: 1,
            ),
          ),
          // fit 을 주지 않으면 Stack 이 자식에게 느슨한 제약을 주고
          // 좌상단에 붙인다 — 카드 내용이 통째로 왼쪽으로 쏠린다.
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: sheen),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(
                  top: isFirst ? AppSpacing.xxl : AppSpacing.lg,
                  bottom: isFirst ? AppSpacing.xxl : AppSpacing.lg,
                  left: AppSpacing.md + coveredInset.left,
                  right: AppSpacing.md + coveredInset.right,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _labels[rank - 1],
                      style: AppTextStyles.bodySmTight.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.6,
                        color: medal,
                      ),
                    ),
                    SizedBox(height: isFirst ? AppSpacing.lg : AppSpacing.md),

                    // 아바타는 손대지 않는다 — 테두리는 티어다.
                    TierAvatar(
                      username: entry.username,
                      avatarUrl: entry.avatarUrl,
                      score: entry.score,
                      radius: isFirst ? 32 : 28,
                      isDark: isDark,
                      borderWidth: isFirst ? 3.0 : 2.5,
                    ),

                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      entry.username,
                      style:
                          (isFirst ? AppTextStyles.body : AppTextStyles.bodySm)
                              .copyWith(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${entry.score}pt',
                      style: (isFirst ? AppTextStyles.h3 : AppTextStyles.body)
                          .copyWith(
                              fontWeight: FontWeight.w700, color: medal),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return AppTappable(
      onTap: () => context.push('${AppRoutes.userProfile}/${entry.userId}'),
      radius: radius,
      // 받은 칸을 꽉 채운다. 안 그러면 카드가 글자 폭만큼 줄어들어
      // (1위 163 → 116) 서로 겹치지 않는다. 겹침이 이 디자인의 전부다.
      child: SizedBox.expand(
        // 뒤 카드는 한 겹 물러난 느낌이 나도록 살짝 가라앉힌다.
        child: isFirst ? card : Opacity(opacity: 0.95, child: card),
      ),
    );
  }
}

class _ScoreRankRow extends StatelessWidget {
  const _ScoreRankRow({
    required this.entry,
    required this.rank,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.isMe,
  });
  final ScoreRankingEntry entry;
  final int rank;
  final bool isDark, isMe;
  final Color accent, sub;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      variant: isMe ? AppCardVariant.tinted : AppCardVariant.surface,
      tintColor: accent,
      tintAlpha: 0.07,
      borderColor: isMe
          ? accent.withValues(alpha: 0.3)
          : (isDark ? AppColors.surface3 : AppColors.lightDivider),
      radius: 12,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(children: [
        SizedBox(
          width: 28,
          child: Text('$rank',
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700, color: sub),
              textAlign: TextAlign.center),
        ),
        const SizedBox(width: 10),
        AppTappable(
          onTap: () => context.push('${AppRoutes.userProfile}/${entry.userId}'),
          child: TierAvatar(
            username: entry.username,
            avatarUrl: entry.avatarUrl,
            score: entry.score,
            radius: 19,
            isDark: isDark,
            borderWidth: 2.5,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Row(children: [
            Text(entry.username,
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600)),
            if (isMe) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: AppRadius.brXs,
                ),
                child: Text('나',
                    style: AppTextStyles.label.copyWith(color: accent)),
              ),
            ],
          ]),
        ),
        Text('${entry.score}pt',
            style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700, color: accent)),
      ]),
    );
  }
}

/// 포디움만 떼어 그려 보기 위한 창구 (테스트·골든 전용).
///
/// `_ScorePodium` 은 비공개라 바깥에서 띄울 수 없다. 화면 전체를 띄우려면
/// 로그인과 네트워크가 필요해서, 디자인을 눈으로 확인할 방법이 없었다.
/// 그 결과 보지 않고 고치는 일이 반복됐다. 이 창구는 그걸 막는다.
@visibleForTesting
class ScorePodiumPreview extends StatelessWidget {
  const ScorePodiumPreview({
    super.key,
    required this.entries,
    required this.isDark,
  });

  final List<ScoreRankingEntry> entries;
  final bool isDark;

  @override
  Widget build(BuildContext context) =>
      _ScorePodium(entries: entries, isDark: isDark);
}
