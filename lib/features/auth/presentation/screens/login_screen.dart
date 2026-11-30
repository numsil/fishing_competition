import 'package:flutter/material.dart';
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
      await ref.read(authRepositoryProvider).signInWithEmail(
        _emailCtrl.text.trim(),
        _pwCtrl.text,
      );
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

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Scaffold(
      body: SafeArea(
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
                      autofillHints: const [AutofillHints.username, AutofillHints.email],
                      decoration: const InputDecoration(
                        hintText: '이메일',
                        prefixIcon: Icon(LucideIcons.mail, size: AppIconSize.md),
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
                        prefixIcon: const Icon(LucideIcons.lock, size: AppIconSize.md),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                            size: AppIconSize.md,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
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
                        onPressed: () => context.push(AppRoutes.passwordChange),
                        child: Text('비밀번호 찾기', style: AppTextStyles.bodySm.copyWith(color: sub)),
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
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('계정이 없으신가요?  ', style: AppTextStyles.bodySm.copyWith(color: sub)),
                  AppTappable(
                    onTap: () => context.go(AppRoutes.signup),
                    child: Text('회원가입', style: AppTextStyles.bodySm.copyWith(color: context.accentColor, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
