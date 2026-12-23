import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/extensions/theme_extensions.dart';
import '../../../core/services/catch_camera_service.dart';
import '../../../core/widgets/app_action_sheet.dart';
import '../../../core/widgets/menu_item.dart';
import '../../league/data/league_model.dart';
import '../data/capture_target.dart';

/// 찍은 사진이 들어갈 곳을 고른다: 지금 시간 안의 내 리그들과 개인 기록.
/// 지금 대상은 강조색으로 보인다. 닫으면 null.
///
/// [extra] 는 후보 목록에 없어도 고를 수 있어야 하는 리그다. 리그 화면에서
/// 찍기 시작했는데 폰에 저장해 둔 목록에는 그 리그가 없을 때 쓴다. 후보와
/// 겹치면 한 번만 보인다.
Future<CaptureTarget?> showCaptureTargetSheet(
  BuildContext context, {
  required List<League> candidates,
  required CaptureTarget current,
  List<CaptureTarget> extra = const [],
}) {
  final accent = context.accentColor;
  final leagues = <CaptureTarget>[
    for (final l in candidates) CaptureTarget.league(l),
  ];
  for (final t in extra) {
    if (t.kind == CatchKind.league &&
        !leagues.any((l) => l.leagueId == t.leagueId)) {
      leagues.add(t);
    }
  }
  bool isCurrent(CaptureTarget t) =>
      t.kind == current.kind && t.leagueId == current.leagueId;

  return showAppActionSheet<CaptureTarget>(
    context,
    title: '어디에 저장할까요?',
    items: [
      for (final t in leagues)
        AppMenuItem(
          icon: LucideIcons.trophy,
          label: t.label,
          showIcon: true,
          color: isCurrent(t) ? accent : null,
          onTap: () => Navigator.pop(context, t),
        ),
      AppMenuItem(
        icon: LucideIcons.user,
        label: '개인 기록',
        showIcon: true,
        color: current.kind == CatchKind.personal ? accent : null,
        onTap: () => Navigator.pop(context, const CaptureTarget.personal()),
      ),
    ],
  );
}
