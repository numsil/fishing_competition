import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/catch_box_providers.dart';

/// 보관함으로 가는 버튼. 보관함에 사진이 있으면 개수를 함께 보인다.
///
/// 서버 목록과 상관없이 보이므로 인터넷 없이도 보관함을 열 수 있다.
/// 개수는 글자로 쓴다: 버튼 속 아이콘은 쓰지 않고(phase6 래칫 0),
/// 아이콘 버튼의 배지는 점이라 개수를 못 담는다.
class CatchBoxButton extends ConsumerWidget {
  const CatchBoxButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(catchBoxItemsProvider).valueOrNull?.length ?? 0;
    return AppButton(
      label: n > 0 ? '보관함 $n' : '보관함',
      fullWidth: false,
      variant: AppButtonVariant.secondary,
      onPressed: () => context.push(AppRoutes.catchBox),
    );
  }
}
