import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/app_colors.dart';
import '../theme/app_icon_size.dart';
import '../theme/app_radius.dart';
import '../theme/app_text_styles.dart';
import '../extensions/theme_extensions.dart';
import 'app_button.dart';

// ── 슬라이드 확인 위젯 ────────────────────────────────────
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({
    super.key,
    this.label = '밀어서 확인',
    required this.onConfirmed,
    this.color,
    this.height = 58.0,
  });

  final String label;
  final VoidCallback onConfirmed;
  final Color? color;
  final double height;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm>
    with SingleTickerProviderStateMixin {
  double _progress = 0;
  bool _confirmed = false;
  double _progressBeforeReset = 0;

  late AnimationController _resetCtrl;
  late Animation<double> _resetAnim;

  static const double _thumbSize = 50.0;
  static const double _threshold = 0.70;

  @override
  void initState() {
    super.initState();
    _resetCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _resetAnim = CurvedAnimation(parent: _resetCtrl, curve: Curves.elasticOut);
    _resetAnim.addListener(() {
      if (mounted) {
        setState(() => _progress = _progressBeforeReset * (1 - _resetAnim.value));
      }
    });
  }

  @override
  void dispose() {
    _resetCtrl.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details, double maxDrag) {
    if (_confirmed) return;
    setState(() {
      _progress = ((_progress * maxDrag + details.delta.dx) / maxDrag)
          .clamp(0.0, 1.0);
    });
  }

  void _onDragEnd(double maxDrag) {
    if (_confirmed) return;
    if (_progress >= _threshold) {
      setState(() => _confirmed = true);
      HapticFeedback.heavyImpact();
      Future.delayed(const Duration(milliseconds: 380), widget.onConfirmed);
    } else {
      _progressBeforeReset = _progress;
      _resetCtrl.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? AppColors.danger;
    // 트랙 틴트는 color 그대로(어두운 내용 뒤 배경). 흰 아이콘이 얹히는 썸만
    // 채움 토큰으로 바꾼다.
    final thumbFill = (color == AppColors.danger || color == AppColors.live)
        ? AppColors.dangerSolid
        : color;

    return LayoutBuilder(
      builder: (context, constraints) {
        final trackWidth = constraints.maxWidth;
        final maxDrag = trackWidth - _thumbSize - 8;
        final thumbLeft = _progress * maxDrag + 4;

        return GestureDetector(
          onHorizontalDragUpdate: (d) => _onDragUpdate(d, maxDrag),
          onHorizontalDragEnd: (_) => _onDragEnd(maxDrag),
          child: Container(
            height: widget.height,
            // 틴트 배경 + 같은 색 테두리는 빨강이 두 겹이 된다
            // (app_colors.dart 의 danger 규칙). 테두리를 빼는 대신
            // 틴트를 0.12 → 0.18 로 올려 트랙 모양이 그대로 읽히게 한다.
            decoration: BoxDecoration(
              color: color.withValues(alpha: context.isDark ? 0.18 : 0.10),
              borderRadius: BorderRadius.circular(widget.height / 2),
            ),
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                // 진행 채우기
                Positioned(
                  left: 0, top: 0, bottom: 0,
                  width: thumbLeft + _thumbSize,
                  child: Container(
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: _progress * 0.25),
                      borderRadius:
                          BorderRadius.circular(widget.height / 2),
                    ),
                  ),
                ),
                // 중앙 라벨
                Center(
                  child: Opacity(
                    opacity: _confirmed
                        ? 0
                        : (1 - _progress * 2.0).clamp(0.0, 1.0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.chevronRight,
                            color: color.withValues(alpha: 0.5),
                            size: AppIconSize.sm),
                        const SizedBox(width: 2),
                        Text(
                          widget.label,
                          style: AppTextStyles.body.copyWith(
                            color: color.withValues(alpha: 0.75),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(LucideIcons.chevronRight,
                            color: color.withValues(alpha: 0.5),
                            size: AppIconSize.sm),
                      ],
                    ),
                  ),
                ),
                // 완료 체크
                if (_confirmed)
                  Center(
                    child: Icon(LucideIcons.check,
                        color: color, size: AppIconSize.md),
                  ),
                // 썸
                Positioned(
                  left: thumbLeft,
                  top: 4,
                  bottom: 4,
                  width: _thumbSize,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: thumbFill,
                      borderRadius:
                          BorderRadius.circular(_thumbSize / 2),
                    ),
                    child: Icon(
                      _confirmed
                          ? LucideIcons.check
                          : LucideIcons.chevronRight,
                      color: AppColors.onDanger,
                      size: AppIconSize.lg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ── 삭제 확인 바텀시트 ────────────────────────────────────
Future<void> showDeleteConfirmSheet(
  BuildContext context, {
  required String title,
  required String content,
  String slideLabel = '밀어서 삭제',
  IconData icon = LucideIcons.trash2,
  required VoidCallback onConfirmed,
}) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: context.isDark ? AppColors.surface1 : Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.brTopXl),
    builder: (ctx) => _DeleteConfirmSheet(
      title: title,
      content: content,
      slideLabel: slideLabel,
      icon: icon,
      isDark: context.isDark,
      onConfirmed: () {
        Navigator.pop(ctx);
        onConfirmed();
      },
    ),
  );
}

class _DeleteConfirmSheet extends StatelessWidget {
  const _DeleteConfirmSheet({
    required this.title,
    required this.content,
    required this.slideLabel,
    required this.icon,
    required this.isDark,
    required this.onConfirmed,
  });

  final String title;
  final String content;
  final String slideLabel;
  final IconData icon;
  final bool isDark;
  final VoidCallback onConfirmed;

  @override
  Widget build(BuildContext context) {
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 핸들
            Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                // 옵션 시트(app_action_sheet) 의 그랩 핸들과 같은 값.
                color: isDark
                    ? Colors.white.withValues(alpha: 0.30)
                    : Colors.black.withValues(alpha: 0.20),
                borderRadius: AppRadius.brXs,
              ),
            ),
            const SizedBox(height: 20),
            // 경고 아이콘
            Container(
              width: 52, height: 52,
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.danger, size: AppIconSize.lg),
            ),
            const SizedBox(height: 14),
            // 제목
            Text(
              title,
              // w800 은 토큰 상한(w700) 밖이다.
              style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            // 내용
            Text(
              content,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm.copyWith(color: sub),
            ),
            const SizedBox(height: 24),
            // 슬라이드 바
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: SlideToConfirm(
                  label: slideLabel,
                  color: AppColors.danger,
                  onConfirmed: onConfirmed,
                ),
              ),
            ),
            const SizedBox(height: 12),
            // 취소 텍스트
            AppButton(
              label: '취소',
              variant: AppButtonVariant.quiet,
              size: AppButtonSize.md,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
