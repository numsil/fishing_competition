import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/app_svg.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../legal/data/legal_versions.dart';
import '../../data/auth_repository.dart';
import '../widgets/consent_section.dart';
import '../widgets/rrn_birth_input.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_app_bar.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/widgets/app_text_field.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  final _pwConfirmCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _realNameCtrl = TextEditingController();
  bool _obscurePw = true;
  bool _obscureConfirm = true;
  bool _loading = false;

  DateTime? _birthDate;
  String? _gender; // 'M' or 'F'
  bool _agreeTerms = false;
  bool _agreePrivacy = false;
  bool _agreeAge = false;
  bool _agreeMarketing = false;

  bool get _agreeAll =>
      _agreeTerms && _agreePrivacy && _agreeAge && _agreeMarketing;
  bool get _requiredAgreed => _agreeTerms && _agreePrivacy && _agreeAge;

  void _setAgreeAll(bool? v) {
    final next = v ?? false;
    setState(() {
      _agreeTerms = next;
      _agreePrivacy = next;
      _agreeAge = next;
      _agreeMarketing = next;
    });
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _pwCtrl.dispose();
    _pwConfirmCtrl.dispose();
    _usernameCtrl.dispose();
    _realNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;
    if (_birthDate == null || _gender == null) {
      AppSnackBar.warning(context, '올바른 생년월일·성별 코드가 아닙니다');
      return;
    }
    if (isUnder14(_birthDate!)) {
      AppSnackBar.error(context, '만 14세 미만은 가입할 수 없습니다');
      return;
    }
    if (!_requiredAgreed) {
      AppSnackBar.warning(context, '필수 약관에 동의해주세요');
      return;
    }
    setState(() => _loading = true);

    try {
      final response = await ref.read(authRepositoryProvider).signUpWithEmail(
        _emailCtrl.text.trim(),
        _pwCtrl.text,
        _usernameCtrl.text.trim(),
        realName: _realNameCtrl.text.trim(),
        birthDate: _birthDate!,
        gender: _gender!,
        marketingAgreed: _agreeMarketing,
        termsVersion: LegalVersions.terms,
        privacyVersion: LegalVersions.privacy,
        marketingVersion: LegalVersions.marketing,
      );

      if (!mounted) return;

      if (response.session != null) {
        // 이메일 확인 없이 바로 로그인됨
        context.go(AppRoutes.feed);
      } else {
        // 이메일 확인 필요
        _showEmailConfirmDialog();
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(context, _parseError(e.toString()));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _parseError(String error) {
    if (error.contains('already registered') || error.contains('already exists')) {
      return '이미 가입된 이메일입니다.';
    }
    if (error.contains('invalid email')) return '올바른 이메일 형식이 아닙니다.';
    if (error.contains('password')) return '비밀번호가 너무 약합니다. 6자 이상 입력해주세요.';
    return '회원가입에 실패했습니다. 다시 시도해주세요.';
  }

  Future<void> _showEmailConfirmDialog() async {
    await showConfirmDialog(
      context,
      title: '이메일 확인',
      content: '${_emailCtrl.text}으로 인증 메일을 발송했습니다.\n이메일을 확인한 후 로그인해주세요.',
      cancelText: null,
      confirmText: '로그인하러 가기',
      confirmColor: AppColors.navy,
    );
    if (mounted) context.go(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Scaffold(
      appBar: AppAppBar(onBack: () => context.go(AppRoutes.login)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Center(
                child: Column(
                  children: [
                    AppSvg(
                      'assets/images/nak_logo.svg',
                      width: 96,
                      color: context.accentColor,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '회원가입',
                      style: AppTextStyles.h1.copyWith(letterSpacing: -0.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Nakstar에 오신 걸 환영합니다',
                      style: AppTextStyles.bodySm.copyWith(color: sub),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 36),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    // 닉네임
                    TextFormField(
                      controller: _usernameCtrl,
                      autofillHints: const [AutofillHints.nickname],
                      decoration: const InputDecoration(
                        hintText: '닉네임',
                        prefixIcon: Icon(LucideIcons.user, size: AppIconSize.md),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return '닉네임을 입력해주세요';
                        if (v.trim().length < 2) return '2자 이상 입력해주세요';
                        if (v.trim().length > 20) return '20자 이하로 입력해주세요';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    // 실명 — 리그 시상 본인 확인용, 관리자 대시보드에서만 보인다
                    AppTextField(
                      controller: _realNameCtrl,
                      hint: '실명',
                      maxLength: 30,
                      prefixIcon: const Icon(LucideIcons.badgeCheck, size: AppIconSize.md),
                      helperText: '리그 시상 때 본인 확인용이며 다른 회원에게 공개되지 않아요',
                      validator: (v) {
                        final t = v?.trim() ?? '';
                        if (t.isEmpty) return '실명을 입력해주세요';
                        if (t.length < 2) return '2자 이상 입력해주세요';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    // 이메일
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.username, AutofillHints.email],
                      decoration: const InputDecoration(
                        hintText: '이메일',
                        prefixIcon: Icon(LucideIcons.mail, size: AppIconSize.md),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) return '이메일을 입력해주세요';
                        if (!v.contains('@') || !v.contains('.')) return '올바른 이메일 형식이 아닙니다';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    // 비밀번호
                    TextFormField(
                      controller: _pwCtrl,
                      obscureText: _obscurePw,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        hintText: '비밀번호 (6자 이상)',
                        prefixIcon: const Icon(LucideIcons.lock, size: AppIconSize.md),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePw ? LucideIcons.eye : LucideIcons.eyeOff,
                            size: AppIconSize.md,
                          ),
                          onPressed: () => setState(() => _obscurePw = !_obscurePw),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) return '비밀번호를 입력해주세요';
                        if (v.length < 6) return '6자 이상 입력해주세요';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    // 비밀번호 확인
                    TextFormField(
                      controller: _pwConfirmCtrl,
                      obscureText: _obscureConfirm,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        hintText: '비밀번호 확인',
                        prefixIcon: const Icon(LucideIcons.lock, size: AppIconSize.md),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirm ? LucideIcons.eye : LucideIcons.eyeOff,
                            size: AppIconSize.md,
                          ),
                          onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) return '비밀번호를 다시 입력해주세요';
                        if (v != _pwCtrl.text) return '비밀번호가 일치하지 않습니다';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    // 주민번호 앞 7자리 (생년월일 6 + 성별 1)
                    RrnBirthInput(
                      onChanged: (parsed) => setState(() {
                        _birthDate = parsed?.birth;
                        _gender = parsed?.gender;
                      }),
                    ),
                    const SizedBox(height: 20),
                    ConsentSection(
                      agreeAll: _agreeAll,
                      agreeTerms: _agreeTerms,
                      agreePrivacy: _agreePrivacy,
                      agreeAge: _agreeAge,
                      agreeMarketing: _agreeMarketing,
                      onAgreeAll: _setAgreeAll,
                      onAgreeTerms: (v) =>
                          setState(() => _agreeTerms = v ?? false),
                      onAgreePrivacy: (v) =>
                          setState(() => _agreePrivacy = v ?? false),
                      onAgreeAge: (v) =>
                          setState(() => _agreeAge = v ?? false),
                      onAgreeMarketing: (v) =>
                          setState(() => _agreeMarketing = v ?? false),
                      onTapTerms: () => context.push(AppRoutes.terms),
                      onTapPrivacy: () => context.push(AppRoutes.privacy),
                    ),
                    const SizedBox(height: 24),
                    AppButton(
                      label: '가입하기',
                      fullWidth: true,
                      onPressed: _loading ? null : _signup,
                      loading: _loading,
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('이미 계정이 있으신가요?  ', style: AppTextStyles.bodySm.copyWith(color: sub)),
                        AppTappable(
                          onTap: () => context.go(AppRoutes.login),
                          child: Text(
                            '로그인',
                            style: AppTextStyles.bodySm.copyWith(color: context.accentColor, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
