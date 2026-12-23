import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../data/auth_repository.dart';
import '../../../../core/theme/app_text_styles.dart';

/// 회원 탈퇴 확인 다이얼로그 → (애플 가입자면 애플 확인) → soft-delete → 로그인 화면 이동.
/// profile_screen 설정 시트, profile_edit 하단 등에서 공통 사용.
Future<void> showWithdrawFlow(BuildContext context, WidgetRef ref) async {
  final repo = ref.read(authRepositoryProvider);
  // 처음 가입 수단이 아니라 "애플이 붙어 있는지"로 본다 — 구글로 만든 뒤
  // 애플을 붙인 계정도 애플 연결을 끊어야 한다 (2026-12-19 실기기에서 찾음).
  final isApple = repo.hasAppleLogin;
  final controller = TextEditingController();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('회원 탈퇴'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '탈퇴 시 다음 사항을 확인해주세요.\n\n'
            '• 작성하신 게시물·조과 기록은 즉시 비공개 처리됩니다\n'
            '• 동일 이메일로 재가입할 수 없습니다\n'
            '• 탈퇴 후 30일간 복구 문의가 가능합니다 (support@nakstar.app)\n'
            // 애플 가입자는 탈퇴 직전에 애플 확인 창이 뜬다 — 놀라지 않게 미리 알린다.
            '${isApple ? '• 애플 로그인 연결을 끊기 위해 애플 확인 창이 한 번 더 뜹니다\n' : ''}'
            '\n'
            '계속하려면 아래에 "탈퇴"를 입력해주세요.',
            style: AppTextStyles.bodySm.copyWith(height: 1.5),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: '탈퇴',
              isDense: true,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('취소'),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (_, value, __) => TextButton(
            onPressed: value.text.trim() == '탈퇴'
                ? () => Navigator.pop(ctx, true)
                : null,
            child: const Text('탈퇴',
                style: TextStyle(color: AppColors.danger)),
          ),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  if (!context.mounted) return;

  // 애플 가입자는 애플 연결을 끊을 일회용 코드를 먼저 받는다 (2026-12-18).
  // 로그인 화면으로 넘어가기 전에 받아야 한다 — 창을 닫으면 탈퇴를 멈추고
  // 이 자리에 남는다.
  String? appleCode;
  if (isApple) {
    final apple = await repo.appleCodeForWithdrawal();
    if (apple.canceled) return;
    appleCode = apple.code;
    if (!context.mounted) return;
  }

  try {
    // navigate 먼저: signOut으로 myProfile 재빌드 시 에러 화면 회피
    context.go(AppRoutes.login);
    await repo.withdraw(appleAuthorizationCode: appleCode);
  } catch (_) {
    if (context.mounted) {
      AppSnackBar.error(context, '탈퇴 처리에 실패했습니다');
    }
  }
}
