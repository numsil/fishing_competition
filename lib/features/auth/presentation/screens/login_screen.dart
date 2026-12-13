import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../../../../core/widgets/app_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/router/app_router.dart';
import '../../data/auth_repository.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/widgets/app_button.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  bool _socialLoading = false;

  @override
  void initState() {
    super.initState();
    // ProviderScope 재생성으로 사라진 안내문(예: 정지 안내)을 화면이 뜨면 표시
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final msg = AuthRepository.pendingLoginMessage;
      if (msg != null && mounted) {
        AuthRepository.pendingLoginMessage = null;
        AppSnackBar.error(context, msg);
      }
    });
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _pwCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      await ref
          .read(authRepositoryProvider)
          .signInWithEmail(_emailCtrl.text.trim(), _pwCtrl.text);
      if (mounted) {
        context.go(AppRoutes.feed);
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().contains('banned')
            ? '이용이 정지된 계정입니다. 문의: support@nakstar.app'
            : '로그인 실패: 이메일과 비밀번호를 확인해주세요.';
        AppSnackBar.error(context, msg);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  /// 구글·애플 공통. [signIn] 이 false 면 사용자가 창을 닫은 것 — 조용히 끝낸다.
  Future<void> _socialLogin(Future<bool> Function() signIn) async {
    if (_loading || _socialLoading) return;
    setState(() => _socialLoading = true);
    try {
      final signedIn = await signIn();
      if (!signedIn || !mounted) return;
      context.go(
        AuthRepository.needsProfileCompletion
            ? AppRoutes.completeProfile
            : AppRoutes.feed,
      );
    } catch (e) {
      if (!mounted) return;
      final s = e.toString();
      // 정지·탈퇴 안내는 pendingLoginMessage 로 따로 뜬다
      if (s.contains('blocked')) {
        final msg = AuthRepository.pendingLoginMessage;
        AuthRepository.pendingLoginMessage = null;
        if (msg != null) AppSnackBar.error(context, msg);
        return;
      }
      AppSnackBar.error(
        context,
        s.contains('google_not_configured')
            ? '구글 로그인은 준비 중입니다.'
            : '로그인에 실패했습니다. 잠시 후 다시 시도해주세요.',
      );
    } finally {
      if (mounted) setState(() => _socialLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark
        ? AppColors.textSecondary
        : AppColors.lightTextSub;

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 64),
                  Center(
                    child: Column(
                      children: [
                        Image.asset(
                          'assets/images/nak_icon.png',
                          width: 110,
                          height: 110,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '우리 동네 낚시 리그 & 조과 SNS',
                          style: AppTextStyles.bodySm.copyWith(color: sub),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 48),
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [
                            AutofillHints.username,
                            AutofillHints.email,
                          ],
                          decoration: const InputDecoration(
                            hintText: '이메일',
                            prefixIcon: Icon(
                              LucideIcons.mail,
                              size: AppIconSize.md,
                            ),
                          ),
                          validator: (v) {
                            if (v?.isEmpty == true) return '이메일을 입력해주세요';
                            if (!v!.contains('@')) return '올바른 이메일 형식이 아닙니다';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _pwCtrl,
                          obscureText: _obscure,
                          autofillHints: const [AutofillHints.password],
                          decoration: InputDecoration(
                            hintText: '비밀번호',
                            prefixIcon: const Icon(
                              LucideIcons.lock,
                              size: AppIconSize.md,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                                size: AppIconSize.md,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                          validator: (v) {
                            if (v?.isEmpty == true) return '비밀번호를 입력해주세요';
                            if (v!.length < 6) return '6자 이상 입력해주세요';
                            return null;
                          },
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () =>
                                context.push(AppRoutes.passwordChange),
                            child: Text(
                              '비밀번호 찾기',
                              style: AppTextStyles.bodySm.copyWith(color: sub),
                            ),
                          ),
                        ),
                        AppButton(
                          label: '로그인',
                          fullWidth: true,
                          onPressed: _loading ? null : _login,
                          loading: _loading,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          '또는',
                          style: AppTextStyles.bodySm.copyWith(color: sub),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Google로 계속하기',
                    variant: AppButtonVariant.secondary,
                    fullWidth: true,
                    leading: const AppSvg('assets/images/google_g.svg'),
                    onPressed: _socialLoading
                        ? null
                        : () => _socialLogin(
                            ref.read(authRepositoryProvider).signInWithGoogle,
                          ),
                  ),
                  // 애플 로그인은 iOS 에서만. 앱스토어 4.8 — 구글 로그인을 두면
                  // 애플 로그인 같은 대안도 있어야 한다. 버튼은 애플 공식 위젯.
                  if (Platform.isIOS) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 48,
                      child: SignInWithAppleButton(
                        text: 'Apple로 계속하기',
                        height: 48,
                        borderRadius: AppRadius.brMd,
                        style: context.isDark
                            ? SignInWithAppleButtonStyle.white
                            : SignInWithAppleButtonStyle.black,
                        onPressed: () {
                          if (_socialLoading) return;
                          _socialLogin(
                            ref.read(authRepositoryProvider).signInWithApple,
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '계정이 없으신가요?  ',
                        style: AppTextStyles.bodySm.copyWith(color: sub),
                      ),
                      AppTappable(
                        onTap: () => context.go(AppRoutes.signup),
                        child: Text(
                          '회원가입',
                          style: AppTextStyles.bodySm.copyWith(
                            color: context.accentColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // 구글·애플 로그인 중: 계정 선택 → 서버 확인 → 화면 이동까지 몇 초
          // 걸린다. 진행 중임을 보이고, 그동안 다른 버튼을 못 누르게 막는다.
          if (_socialLoading)
            Positioned.fill(
              child: AbsorbPointer(
                child: ColoredBox(
                  color: AppColors.bg.withValues(alpha: 0.6),
                  child: const Center(child: CircularProgressIndicator()),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
