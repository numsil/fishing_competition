import 'package:flutter/material.dart';
import '../../../../core/utils/entry_fee.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/league_model.dart';
import '../../data/league_repository.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_icon_size.dart';

class LeagueScreen extends ConsumerStatefulWidget {
  const LeagueScreen({super.key});

  @override
  ConsumerState<LeagueScreen> createState() => _LeagueScreenState();
}

class _LeagueScreenState extends ConsumerState<LeagueScreen> {
  int _filter = 0;
  String _query = '';
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  // 0=전체, 1=모집중, 2=진행중, 3=종료
  static const _filters = ['전체', '모집중', '진행중', '종료'];
  static const _filterStatuses = ['', 'recruiting', 'in_progress', 'completed'];

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    // 검색/필터 활성 시는 페이지네이션 비활성 (현재 페이지에서만 필터)
    if (_query.isNotEmpty || _filter != 0) return;
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      ref.read(leaguesProvider.notifier).loadMore();
    }
  }

  List<League> _applyFilter(List<League> all) {
    var result = all;

    // 상태 필터
    final status = _filterStatuses[_filter];
    if (status.isNotEmpty) {
      result = result.where((l) => l.status == status).toList();
    }

    // 검색어
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      result = result
          .where((l) =>
              l.title.toLowerCase().contains(q) ||
              l.location.toLowerCase().contains(q))
          .toList();
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? const Color(0xFF555555) : const Color(0xFFCCCCCC);

    return Scaffold(
      appBar: AppAppBar(
        title: '리그',
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/league/create'),
            icon: Icon(LucideIcons.plus, size: AppIconSize.md, color: context.accentColor),
            label: Text('개설', style: TextStyle(color: context.accentColor, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: Column(
        children: [
          // 검색
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: '지역, 대회명으로 검색',
                hintStyle: TextStyle(color: sub, fontSize: 14),
                prefixIcon: Icon(LucideIcons.search, color: sub, size: AppIconSize.md),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: Icon(LucideIcons.x, color: sub, size: AppIconSize.sm),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          // 필터
          SizedBox(
            height: 36,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _filters.length,
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => setState(() => _filter = i),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: _filter == i ? context.accentColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _filter == i
                          ? context.accentColor
                          : (context.isDark ? AppColors.surface2 : AppColors.lightDivider),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      _filters[i],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _filter == i
                            ? (context.isDark ? Colors.black : Colors.white)
                            : const Color(0xFF888888),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // 리스트
          Expanded(
            child: ref.watch(leaguesProvider).when(
              skipLoadingOnReload: true,
              data: (leaguesData) {
                final filtered = _applyFilter(leaguesData);

                if (filtered.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () => ref.refresh(leaguesProvider.future),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 160),
                        Center(
                          child: Text(
                            _query.isNotEmpty
                                ? '검색 결과가 없습니다.'
                                : '해당하는 리그가 없습니다.',
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final showLoadMore = _query.isEmpty &&
                    _filter == 0 &&
                    ref.read(leaguesProvider.notifier).hasMore &&
                    leaguesData.isNotEmpty;
                final itemCount = filtered.length + (showLoadMore ? 1 : 0);

                return RefreshIndicator(
                  onRefresh: () => ref.refresh(leaguesProvider.future),
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: itemCount,
                    itemBuilder: (context, index) {
                      if (showLoadMore && index == filtered.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final l = filtered[index];
                      final startStr = DateFormat('M/d').format(l.startTime);
                      final endStr = DateFormat('M/d').format(l.endTime);

                      _Status stat = _Status.open;
                      if (l.status == 'in_progress') {
                        stat = _Status.live;
                      } else if (l.status == 'completed') {
                        stat = _Status.ended;
                      } else if (l.status == 'canceled') {
                        stat = _Status.canceled;
                      }

                      return _LeagueItem(
                        id: l.id,
                        title: l.title,
                        location: l.location,
                        date: startStr == endStr ? startStr : '$startStr ~ $endStr',
                        participants: l.participantsCount,
                        max: l.maxParticipants,
                        prize: formatEntryFee(l.entryFee, freeLabel: '무료 참가'),
                        status: stat,
                        rule: l.shortDescription ?? '',
                        hostUsername: l.hostUsername,
                        startTime: l.startTime,
                        endTime: l.endTime,
                        isPublic: l.isPublic,
                      );
                    },
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) => RefreshIndicator(
                onRefresh: () => ref.refresh(leaguesProvider.future),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 160),
                    Center(
                      child: Text(
                        '오류가 발생했습니다: $e',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Status { live, open, ended, canceled }

class _LeagueItem extends StatelessWidget {
  const _LeagueItem({
    required this.id,
    required this.title,
    required this.location,
    required this.date,
    required this.participants,
    required this.max,
    required this.prize,
    required this.status,
    required this.rule,
    required this.hostUsername,
    required this.startTime,
    required this.endTime,
    required this.isPublic,
  });

  final String id, title, location, date, prize, rule, hostUsername;
  final int participants, max;
  final _Status status;
  final DateTime startTime, endTime;
  final bool isPublic;

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? const Color(0xFF666666) : const Color(0xFF999999);
    final bg = context.isDark ? AppColors.surface1 : Colors.white;
    final border = context.isDark ? AppColors.surface2 : AppColors.lightDivider;

    final (statusText, statusColor) = switch (status) {
      _Status.live => ('LIVE', AppColors.live),
      _Status.open => ('모집중', AppColors.success),
      _Status.ended => ('종료', sub),
      _Status.canceled => ('취소', AppColors.danger),
    };

    return GestureDetector(
      onTap: () => context.push('/league/detail/$id'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 상단: 상태 + 제목
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _VisibilityBadge(isPublic: isPublic, sub: sub),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // 중간: 정보
            Row(
              children: [
                Icon(LucideIcons.mapPin, size: 12, color: sub),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: sub)),
                ),
                const SizedBox(width: 12),
                Icon(LucideIcons.calendar, size: 12, color: sub),
                const SizedBox(width: 4),
                Text(date, style: TextStyle(fontSize: 12, color: sub)),
                if (hostUsername.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Icon(LucideIcons.user, size: 12, color: sub),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(hostUsername,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: sub)),
                  ),
                ],
              ],
            ),
            if (startTime.hour != 0 || startTime.minute != 0 ||
                endTime.hour != 0 || endTime.minute != 0) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(LucideIcons.clock, size: 12, color: sub),
                  const SizedBox(width: 4),
                  Text(
                    '${DateFormat('HH:mm').format(startTime)} ~ ${DateFormat('HH:mm').format(endTime)}',
                    style: TextStyle(fontSize: 12, color: sub),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            // 하단: 참가 바 + 상금 + 규칙
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$participants / $max명', style: TextStyle(fontSize: 11, color: sub)),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: participants / max,
                          backgroundColor: context.isDark
                              ? const Color(0xFF2A2A2A)
                              : const Color(0xFFF0F0F0),
                          valueColor: AlwaysStoppedAnimation(context.accentColor),
                          minHeight: 3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      prize,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.accentColor,
                      ),
                    ),
                    Text(rule, style: TextStyle(fontSize: 11, color: sub)),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VisibilityBadge extends StatelessWidget {
  const _VisibilityBadge({required this.isPublic, required this.sub});
  final bool isPublic;
  final Color sub;

  @override
  Widget build(BuildContext context) {
    final color = isPublic ? AppColors.success : sub;
    final icon = isPublic ? LucideIcons.globe : LucideIcons.lock;
    final label = isPublic ? '공개' : '비공개';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
