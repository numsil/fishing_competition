import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';

/// 셔플로 팀이 바뀐 사람 수.
///
/// **`after` 를 기준으로 센다.** 결과를 모르는 사람(after 에 없는 사람)은
/// 바뀌었는지 알 수 없으므로 세지 않는다 — 모르는 것을 "안 바뀜"으로
/// 치면 이동 인원이 실제보다 적게 나온다.
///
/// `null` 은 미배정이다. 미배정에서 팀으로 들어온 것도 이동으로 센다.
///
/// 균등 분할에서는 이 값이 **항상 짝수**다 (한 명이 나가면 반드시 한 명이
/// 들어온다). 1 이나 3 이 보이면 정원이 안 맞거나 미배정이 섞인 것이다.
int shuffleMovedCount({
  required Map<String, String?> before,
  required Map<String, String?> after,
}) {
  var moved = 0;
  after.forEach((userId, teamId) {
    if (before[userId] != teamId) moved++;
  });
  return moved;
}

/// 슬롯 한 칸이 몇 줄 필요한가 — 가장 많이 받은 팀의 인원.
///
/// 결과가 오기 전에는 균등 분할을 가정해 `ceil(인원 / 팀수)` 로 그린다.
/// 결과가 온 뒤 한 팀이 그보다 많으면(정원이 안 맞는 리그) 늘린다. 줄이지
/// 않는 이유: 돌던 칸이 사라지면 화면이 튄다.
int shuffleSlotRowCount({
  required int peopleCount,
  required int teamCount,
  Map<String, int>? sizeByTeamId,
}) {
  if (teamCount <= 0) return 0;
  var rows = (peopleCount + teamCount - 1) ~/ teamCount;
  if (sizeByTeamId != null) {
    for (final n in sizeByTeamId.values) {
      rows = math.max(rows, n);
    }
  }
  return math.max(rows, 1);
}

/// 슬롯의 열 하나 = 팀 하나.
class ShuffleSlotTeam {
  const ShuffleSlotTeam({required this.id, required this.name, this.colorKey});

  final String id;
  final String name;

  /// `league_teams.color` 에 저장된 색 키.
  final String? colorKey;
}

/// 릴에서 돌아가는 사람 하나.
class ShuffleSlotPerson {
  const ShuffleSlotPerson({
    required this.userId,
    required this.name,
    this.beforeTeamId,
  });

  final String userId;
  final String name;

  /// 셔플 **직전** 팀. 멈춘 뒤 이동 표시를 가르는 기준이다.
  final String? beforeTeamId;
}

/// 자동 셔플 결과를 슬롯머신처럼 돌려서 보여준다.
///
/// 열이 팀이고, 각 칸에서 **참가자 이름이 돌아간다.** 거꾸로(사람 고정,
/// 팀이 돌아감) 만들면 "이 사람이 어디 갈까"가 되어 한 칸씩 결과가 뻔히
/// 보인다. 슬롯의 긴장은 "이 자리에 **누가** 올까"에서 온다.
///
/// **연출일 뿐이다.** 팀을 정하는 건 서버(`shuffle_league_teams`)이고, 이
/// 화면은 `result` 가 가져온 그 결과에 착지할 뿐이다. 호스트가 언제 멈추든
/// 결과는 같다 — 그래서 버튼이 `정지` 가 아니라 `결과 확인` 이다.
///
/// 이게 필요한 이유: 공정한 무작위는 5대 5에서 10번 중 1번꼴로 두 명만
/// 맞바뀐다. 명단이 소리 없이 갱신되면 호스트는 그걸 "셔플이 안 먹었다"로
/// 읽는다. 돌아가는 걸 보여주고 이동 인원을 세어 주면 같은 결과가 고장이
/// 아니라 결과로 읽힌다.
///
/// 반환값: 실패했으면 그 에러, 아니면 null.
Future<Object?> showTeamShuffleSlotDialog({
  required BuildContext context,
  required List<ShuffleSlotTeam> teams,
  required List<ShuffleSlotPerson> people,
  required Future<Map<String, String?>> result,
}) {
  return showDialog<Object?>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _TeamShuffleSlotDialog(
      teams: teams,
      people: people,
      result: result,
    ),
  );
}

const double _kCellH = 36;
const double _kCellW = 104;
const double _kGap = 8;

/// 한 칸이 멈추고 다음 칸이 멈추기까지의 간격. 전부 동시에 멈추면
/// 슬롯이 아니라 그냥 화면 전환이다.
const Duration _kStagger = Duration(milliseconds: 95);
const Duration _kLandDuration = Duration(milliseconds: 1000);

class _TeamShuffleSlotDialog extends StatefulWidget {
  const _TeamShuffleSlotDialog({
    required this.teams,
    required this.people,
    required this.result,
  });

  final List<ShuffleSlotTeam> teams;
  final List<ShuffleSlotPerson> people;
  final Future<Map<String, String?>> result;

  @override
  State<_TeamShuffleSlotDialog> createState() => _TeamShuffleSlotDialogState();
}

class _TeamShuffleSlotDialogState extends State<_TeamShuffleSlotDialog> {
  Map<String, String?>? _after;
  Object? _error;

  /// 호스트가 `결과 확인` 을 눌렀는가. 결과가 아직 안 왔으면 눌러 둔 채로
  /// 기다렸다가 도착하는 즉시 착지한다.
  bool _stopRequested = false;

  /// 마지막 칸까지 다 멈췄는가.
  bool _landed = false;

  Timer? _landedTimer;

  @override
  void initState() {
    super.initState();
    widget.result.then((after) {
      if (!mounted) return;
      setState(() => _after = after);
      _maybeScheduleLanded();
    }).catchError((Object e) {
      if (mounted) setState(() => _error = e);
    });
  }

  @override
  void dispose() {
    _landedTimer?.cancel();
    super.dispose();
  }

  bool get _landing => _stopRequested && _after != null;

  void _maybeScheduleLanded() {
    if (!_landing || _landedTimer != null) return;
    final cells = widget.teams.length * _rowCount;
    _landedTimer = Timer(
      _kStagger * math.max(cells - 1, 0) + _kLandDuration,
      () {
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        setState(() => _landed = true);
      },
    );
  }

  void _stop() {
    HapticFeedback.selectionClick();
    setState(() => _stopRequested = true);
    _maybeScheduleLanded();
  }

  /// 팀별 배정 명단 (결과 도착 후). 열 i 의 r 번째 칸에 들어갈 사람이다.
  ///
  /// 참가자 목록 순서(순위 순)를 그대로 따라 담는다 — 같은 결과를 두 번
  /// 그려도 자리가 바뀌지 않아야 한다.
  Map<String, List<ShuffleSlotPerson>> get _rosterByTeamId {
    final after = _after;
    final roster = {for (final t in widget.teams) t.id: <ShuffleSlotPerson>[]};
    if (after == null) return roster;
    for (final p in widget.people) {
      roster[after[p.userId]]?.add(p);
    }
    return roster;
  }

  int get _rowCount => shuffleSlotRowCount(
        peopleCount: widget.people.length,
        teamCount: widget.teams.length,
        sizeByTeamId: _after == null
            ? null
            : {
                for (final e in _rosterByTeamId.entries) e.key: e.value.length,
              },
      );

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final after = _after;

    final before = {for (final p in widget.people) p.userId: p.beforeTeamId};
    final moved =
        after == null ? 0 : shuffleMovedCount(before: before, after: after);
    final movedUserIds = <String>{
      if (after != null)
        for (final e in after.entries)
          if (before[e.key] != e.value) e.key,
    };

    final roster = _rosterByTeamId;
    final rows = _rowCount;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 44),
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.brLg),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── 머리 ──
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('자동 셔플',
                      style: AppTextStyles.h3
                          .copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    _landed
                        ? '${widget.people.length}명 재배정 · $moved명 이동'
                        : _error != null
                            ? '셔플에 실패했습니다'
                            : '팀을 섞는 중입니다',
                    style: AppTextStyles.bodySm.copyWith(
                      color: _landed ? context.accentColor : sub,
                      fontWeight: _landed ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                  if (_landed && moved > 0) ...[
                    const SizedBox(height: 2),
                    Text('• 표시는 팀이 바뀐 사람입니다',
                        style: AppTextStyles.label.copyWith(color: sub)),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),

            // ── 슬롯판 ──
            //
            // 팀이 많으면 가로로 넘친다. 세로(줄) 스크롤 안에 가로(팀)
            // 스크롤을 둔다 — 축이 다르므로 서로 먹지 않는다.
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Column(
                    children: [
                      // 팀 이름 머리줄
                      Row(
                        children: [
                          for (final t in widget.teams) ...[
                            _TeamHeader(team: t),
                            const SizedBox(width: _kGap),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (var r = 0; r < rows; r++) ...[
                        Row(
                          children: [
                            for (var i = 0; i < widget.teams.length; i++) ...[
                              SizedBox(
                                width: _kCellW,
                                child: _Reel(
                                  people: widget.people,
                                  team: widget.teams[i],
                                  target: _landing
                                      ? _targetUserId(roster, i, r)
                                      : null,
                                  landing: _landing,
                                  landed: _landed,
                                  movedUserIds: movedUserIds,
                                  delay: _kStagger *
                                      (r * widget.teams.length + i),
                                  startPhase: (r * 3 + i) * 0.41,
                                ),
                              ),
                              const SizedBox(width: _kGap),
                            ],
                          ],
                        ),
                        const SizedBox(height: _kGap),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),

            // ── 버튼 ──
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              child: _error != null
                  ? AppButton(
                      label: '닫기',
                      fullWidth: true,
                      variant: AppButtonVariant.outline,
                      onPressed: () => Navigator.of(context).pop(_error),
                    )
                  : _landed
                      ? AppButton(
                          label: '확인',
                          fullWidth: true,
                          onPressed: () => Navigator.of(context).pop(),
                        )
                      : AppButton(
                          label: _stopRequested ? '결과 받는 중' : '결과 확인',
                          fullWidth: true,
                          loading: _stopRequested,
                          onPressed: _stopRequested ? null : _stop,
                        ),
            ),
          ],
        ),
      ),
    );
  }

  /// 열 i, 줄 r 칸에 착지할 사람의 id. 그 자리가 비면 null (빈 칸).
  String? _targetUserId(
    Map<String, List<ShuffleSlotPerson>> roster,
    int i,
    int r,
  ) {
    final list = roster[widget.teams[i].id] ?? const <ShuffleSlotPerson>[];
    return r < list.length ? list[r].userId : null;
  }
}

class _TeamHeader extends StatelessWidget {
  const _TeamHeader({required this.team});

  final ShuffleSlotTeam team;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.teamColor(team.colorKey);
    return SizedBox(
      width: _kCellW,
      child: Column(
        children: [
          Text(
            team.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySm.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Container(height: 3, decoration: BoxDecoration(
            color: color,
            borderRadius: AppRadius.brPill,
          )),
        ],
      ),
    );
  }
}

/// 한 칸. 참가자 이름이 세로로 돌아간다.
class _Reel extends StatefulWidget {
  const _Reel({
    required this.people,
    required this.team,
    required this.target,
    required this.landing,
    required this.landed,
    required this.movedUserIds,
    required this.delay,
    required this.startPhase,
  });

  final List<ShuffleSlotPerson> people;
  final ShuffleSlotTeam team;

  /// 착지할 사람의 id. `landing` 이 true 이고 이 값이 null 이면 **빈 칸**에
  /// 착지한다 (정원보다 사람이 적은 팀의 남는 자리).
  final String? target;
  final bool landing;
  final bool landed;
  final Set<String> movedUserIds;
  final Duration delay;

  /// 칸마다 시작 위치를 어긋나게 해서 전부 한 몸처럼 움직이지 않게 한다.
  final double startPhase;

  @override
  State<_Reel> createState() => _ReelState();
}

class _ReelState extends State<_Reel> with TickerProviderStateMixin {
  late final AnimationController _spin;
  late final AnimationController _land;
  bool _stopped = false;

  /// 릴에 걸린 칸들. 마지막 한 칸은 **빈 자리**다 (null).
  late final List<ShuffleSlotPerson?> _items = [...widget.people, null];

  int get _n => _items.length;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      // 사람이 많아도 흐르는 속도는 같게 — 한 칸당 시간을 고정한다.
      duration: Duration(milliseconds: 55 * _n),
    )..repeat();
    _land = AnimationController.unbounded(vsync: this);
    if (widget.landing) _startLanding();
  }

  @override
  void didUpdateWidget(_Reel old) {
    super.didUpdateWidget(old);
    if (!old.landing && widget.landing) _startLanding();
  }

  @override
  void dispose() {
    _spin.dispose();
    _land.dispose();
    super.dispose();
  }

  double get _pos =>
      _stopped ? _land.value : widget.startPhase + _spin.value * _n;

  Future<void> _startLanding() async {
    await Future<void>.delayed(widget.delay);
    if (!mounted || _stopped) return;
    final target = widget.target == null
        ? _n - 1
        : _items.indexWhere((p) => p?.userId == widget.target);
    final cur = _pos;
    // 지금 자리에서 최소 한 바퀴 더 돌고, 목표 칸에 맞아떨어지는 첫 자리에
    // 멈춘다. 바로 멈추면 "돌다가 걸렸다"로 보인다.
    var end = cur.floorToDouble();
    while (end < cur + _n || (end.toInt() % _n) != (target < 0 ? 0 : target)) {
      end += 1;
    }
    _spin.stop();
    setState(() => _stopped = true);
    _land.value = cur;
    await _land.animateTo(end,
        duration: _kLandDuration, curve: Curves.easeOutQuart);
    if (mounted) HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _kCellH,
      child: ClipRRect(
        borderRadius: AppRadius.brSm,
        child: AnimatedBuilder(
          animation: _stopped ? _land : _spin,
          builder: (context, _) {
            final pos = _pos;
            final base = pos.floor();
            final frac = pos - base;
            return Stack(
              children: [
                for (var k = 0; k <= 1; k++)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: (k - frac) * _kCellH,
                    child: _cell(_items[((base + k) % _n + _n) % _n]),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cell(ShuffleSlotPerson? person) {
    final color = AppColors.teamColor(widget.team.colorKey);
    final isDark = context.isDark;
    final showMoved =
        widget.landed && person != null && widget.movedUserIds.contains(person.userId);

    return Container(
      height: _kCellH,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        // 테두리 대신 틴트 배경만으로 경계를 만든다 (디자인 spec §5).
        color: person == null
            ? (isDark ? AppColors.surface2 : AppColors.lightDivider.withValues(alpha: 0.5))
            : color.withValues(alpha: 0.22),
        borderRadius: AppRadius.brSm,
      ),
      child: person == null
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (showMoved) ...[
                    Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: AppColors.warning,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySm.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
