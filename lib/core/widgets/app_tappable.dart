import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_durations.dart';

/// 탭 가능한 모든 요소의 기반 위젯.
///
/// 눌림 반응, 비활성 처리, 최소 히트영역을 **한 곳에서** 정의한다.
/// 이 위젯을 고치면 앱 전체의 탭 반응이 바뀐다.
///
/// `lib/features`에서 `GestureDetector` / `InkWell`을 직접 쓰지 말고
/// 이 위젯이나 이를 기반으로 한 `AppButton` / `AppIconButton` /
/// `AppListRow`를 쓴다. 예외는 실제 제스처(드래그·핀치줌·스와이프)를
/// 처리하는 경우뿐이다 (spec 5.1.1 C).
///
/// Material 리플을 쓰지 않는다 — 리플은 "Flutter 기본 앱"의 신호다.
/// 대신 scale 축소 + surface2 오버레이로 눌림을 표현한다.
///
/// 비활성이어도 탭을 삼킨다(`HitTestBehavior.opaque`). 의도된 동작이다 —
/// 비활성 버튼 아래 위젯이 대신 눌리면 안 된다.
///
/// 위임하는 위젯이 자체 크기를 관리하면(버튼·카드·리스트 로우) `minHitSize: 0`
/// 을 넘겨 확장을 끈다.
class AppTappable extends StatefulWidget {
  const AppTappable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.radius,
    this.enabled = true,
    this.minHitSize = 44.0,
    this.pressedScale = 0.98,
    this.disabledOpacity = 0.45,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// 눌림 오버레이를 깎을 모서리. 자식의 radius와 맞춘다.
  final BorderRadius? radius;

  /// false면 비활성. [onTap]과 [onLongPress]가 모두 null인 경우도 비활성이다.
  final bool enabled;

  /// 최소 터치 영역 한 변. 자식이 이보다 작으면 영역을 넓힌다.
  /// 전체폭 로우처럼 확장이 필요 없으면 0을 준다.
  final double minHitSize;

  final double pressedScale;
  final double disabledOpacity;

  @override
  State<AppTappable> createState() => _AppTappableState();
}

class _AppTappableState extends State<AppTappable> {
  bool _pressed = false;

  bool get _enabled =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  DateTime? _pressedAt;

  static const Duration _minPressVisible = Duration(milliseconds: 90);

  void _setPressed(bool v) {
    // 해제는 비활성 상태에서도 통과시켜야 한다. 누른 채로 enabled 가 false 가
    // 되면 눌림 상태에 영원히 갇힌다.
    if (_pressed == v || (v && !_enabled)) return;
    setState(() {
      _pressed = v;
      if (v) _pressedAt = DateTime.now();
    });
  }

  /// 짧은 탭에서도 눌림이 한 프레임 이상 보이게 한다.
  ///
  /// `TapGestureRecognizer` 는 `kPressTimeout`(100ms) 이 지나야 `onTapDown` 을
  /// 보내고, 그보다 짧은 탭에서는 `onTapUp` 직전에 동기적으로 보낸다. 그대로
  /// 두면 한 이벤트 안에서 눌림이 켜졌다 꺼져 프레임이 그려지지 않는다.
  Future<void> _releasePressed() async {
    final held = _pressedAt == null
        ? Duration.zero
        : DateTime.now().difference(_pressedAt!);
    final remain = _minPressVisible - held;
    if (remain > Duration.zero) await Future<void>.delayed(remain);
    if (mounted) _setPressed(false);
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.radius ?? BorderRadius.zero;

    Widget result = widget.child;

    // 눌림 오버레이. 자식 위에 얇게 덮는다.
    result = Stack(
      // passthrough 가 필수다. 기본 StackFit.loose 는 부모의 타이트 제약을
      // 느슨하게 바꿔 버려, 내용에 맞춰 줄어드는 자식(AppCard·AppListRow)이
      // 전체폭을 채우지 못하고 좌상단으로 쪼그라든다.
      fit: StackFit.passthrough,
      // 기본 Clip.hardEdge 는 자식이 경계 밖에 그리는 것(배지, 그림자)을 자른다.
      clipBehavior: Clip.none,
      children: [
        result,
        if (_pressed)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surface2.withValues(alpha: 0.5),
                  borderRadius: radius,
                ),
              ),
            ),
          ),
      ],
    );

    result = AnimatedScale(
      scale: _pressed ? widget.pressedScale : 1.0,
      duration: AppDurations.instant,
      curve: Curves.easeOut,
      child: result,
    );

    result = Opacity(
      opacity: _enabled ? 1.0 : widget.disabledOpacity,
      child: result,
    );

    if (widget.minHitSize > 0) {
      // `Center`를 쓰지 않는다 — `Center`는 가용 폭을 모두 차지해
      // 200×60 자식도 화면 폭으로 늘어난다. 단일 자식 `Stack`은 자식
      // 크기로 줄어들면서 `ConstrainedBox`의 최소값만 적용받는다.
      result = ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: widget.minHitSize,
          minHeight: widget.minHitSize,
        ),
        // 여기는 loose 를 유지해야 한다 — passthrough 로 바꾸면 44 최소값이
        // 자식에게 강제돼 12px 아이콘이 늘어난다.
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [result],
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _enabled ? widget.onTap : null,
      onLongPress: _enabled ? widget.onLongPress : null,
      // 비활성이면 인식기를 아예 등록하지 않는다. 등록돼 있으면 Flutter 가
      // 시맨틱 탭 액션을 노출해 스크린리더가 비활성 컨트롤을 "활성화 가능"으로
      // 안내한다.
      onTapDown: _enabled ? (_) => _setPressed(true) : null,
      onTapUp: _enabled ? (_) => _releasePressed() : null,
      onTapCancel: _enabled ? () => _releasePressed() : null,
      child: result,
    );
  }
}
