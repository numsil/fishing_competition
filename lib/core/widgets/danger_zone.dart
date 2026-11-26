import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'app_list_row.dart';
import 'app_section_header.dart';

/// 위험 구역의 한 항목.
///
/// [description] 이 필수다 — 결과를 설명하지 않는 위험 액션을 만들 수 없게
/// 한다.
class DangerAction {
  const DangerAction({
    required this.label,
    required this.description,
    required this.onTap,
  });

  final String label;

  /// 실행하면 무슨 일이 일어나는지 한 줄로. 중성색으로 나온다.
  final String description;

  /// 보통 `showDeleteConfirmSheet`(SlideToConfirm)를 띄운다.
  final VoidCallback onTap;
}

/// 위험 액션 격리 컨테이너.
///
/// 화면 **스크롤 맨 아래**에 둔다. 상단 간격 48([AppSpacing.block])을 스스로
/// 넣으므로 호출부가 간격을 잊어도 본문에 붙지 않는다. [actions] 가 비면
/// 헤더도 간격도 없이 아무것도 렌더하지 않는다.
///
/// **Phase 5 이관.** `league_manage_screen.dart:1288` 의 "대회 종료" 는 본문
/// 중간에 빨강이 5겹(foreground + 배경 14% + 테두리 60% + 아이콘 + 텍스트)인
/// 버튼으로 떠 있어 "저장" 과 같은 무게로 보였고, 화면 하나에 빨간 요소가 7개
/// 였다. 그런 버튼을 [DangerAction] 으로 바꿔 이 위젯에 모은다. 빨강은 행의
/// **라벨 텍스트 1겹**뿐이고 배경·테두리에는 쓰지 않는다. 결과는
/// [DangerAction.description] 에 중성색으로 적는다.
///
/// **`micro` 헤더 예외.** [AppSectionHeader] 의 `micro`(textTertiary)는 관리 화면에
/// 쓰지 않는 게 원칙이나, 이 위젯은 `bg` 위에 직접 렌더되므로(AA 4.68) 쓴다.
/// 카드(surface1~3) 안에 넣으면 대비가 4.33/4.00/3.54 로 미달이니 넣지 말 것.
///
/// 좌우 여백은 호출부가 정한다. 여기서 들여쓰면 헤더만 밀려 아래 그룹과
/// 어긋난다. 폭: 타이트하면 전체 폭, 느슨하면 가장 넓은 행에 맞춘다.
class DangerZone extends StatelessWidget {
  const DangerZone({
    super.key,
    required this.actions,
    this.title = '위험 구역',
    this.topSpacing,
  });

  final List<DangerAction> actions;
  final String title;

  /// 상단 간격. 기본 [AppSpacing.block] (48).
  final double? topSpacing;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();

    // IntrinsicWidth + stretch: 타이트 폭에서는 그 폭, 느슨한 폭에서는 가장
    // 넓은 행 폭으로 헤더와 그룹이 같은 폭·같은 좌측선에 놓인다. stretch 만
    // 쓰면 느슨한 폭에서 화면 전체로 펼쳐지고, start 정렬은 타이트 폭에서
    // 그룹이 줄어든다.
    return IntrinsicWidth(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            key: const Key('danger-zone-gap'),
            height: topSpacing ?? AppSpacing.block,
          ),
          AppSectionHeader(title: title, micro: true),
          const SizedBox(height: AppSpacing.md),
          AppListGroup(
            children: [
              for (final a in actions)
                AppListRow(
                  label: a.label,
                  subtitle: a.description,
                  danger: true,
                  onTap: a.onTap,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
