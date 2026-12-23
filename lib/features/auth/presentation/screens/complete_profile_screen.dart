import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../legal/data/legal_versions.dart';
import '../../data/auth_repository.dart';
import '../widgets/consent_section.dart';
import '../widgets/rrn_birth_input.dart';

/// 구글·애플로 처음 들어온 사람의 추가 정보 입력.
///
/// 이메일 가입 화면과 같은 정보(닉네임·실명·생년월일·성별·약관 동의)를 받는다.
/// 실명은 리그 시상 본인 확인용으로 관리자 대시보드에서만 보인다. 애플
/// 가입자는 실명이 선택이다(애플 로그인 뒤 이름을 다시 요구하면 심사 거절).
/// 이메일·비밀번호는 받지 않는다 — 애플 로그인 뒤 이메일을 다시 묻는 것은
/// 앱스토어 심사 거절 사유다.
///
/// 이 화면을 끝내기 전엔 앱에 들어가지 못한다(스플래시·로그인이 여기로
/// 보낸다). 뒤로가기는 로그아웃이다.
class CompleteProfileScreen extends ConsumerStatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  ConsumerState<CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends ConsumerState<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _realNameCtrl = TextEditingController();
  late final bool _realNameOptional;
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

  @override
  void initState() {
    super.initState();
    // 계정이 준 이름을 미리 채운다.
    //   - 구글: 구글 프로필 이름 → 닉네임 칸 (구글 이름은 사용자가 정한 표시
    //     이름이라 닉네임으로 쓰는 게 자연스럽다)
    //   - 애플: 애플 계정 이름(성+이름) → 실명 칸. 첫 로그인 때 저장해 둔
    //     값이다(AuthRepository.signInWithApple).
    final isApple = ref.read(authRepositoryProvider).isAppleAccount;
    _realNameOptional = isApple;
    final meta = Supabase.instance.client.auth.currentUser?.userMetadata;
    final name = ((meta?['full_name'] ?? meta?['name']) as String?)?.trim() ?? '';
    if (isApple) {
      _realNameCtrl.text = name.length > 30 ? name.substring(0, 30) : name;
    } else {
      _usernameCtrl.text = name.length > 20 ? name.substring(0, 20) : name;
    }
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _realNameCtrl.dispose();
    super.dispose();
  }

  void _setAgreeAll(bool? v) {
    final next = v ?? false;
    setState(() {
      _agreeTerms = next;
      _agreePrivacy = next;
      _agreeAge = next;
      _agreeMarketing = next;
    });
  }

  Future<void> _submit() async {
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
      await ref.read(authRepositoryProvider).completeSocialProfile(
            username: _usernameCtrl.text.trim(),
            realName: _realNameCtrl.text.trim().isEmpty ? null : _realNameCtrl.text.trim(),
            birthDate: _birthDate!,
            gender: _gender!,
            marketingAgreed: _agreeMarketing,
            termsVersion: LegalVersions.terms,
            privacyVersion: LegalVersions.privacy,
            marketingVersion: LegalVersions.marketing,
          );
      if (mounted) context.go(AppRoutes.feed);
    } catch (e) {
      if (!mounted) return;
      // 다른 기기에서 이미 끝냈으면 그냥 들여보낸다
      if (e.toString().contains('already_completed')) {
        context.go(AppRoutes.feed);
        return;
      }
      AppSnackBar.error(context, '저장에 실패했습니다. 다시 시도해주세요.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 가입을 그만두면 로그아웃. 다음에 다시 로그인하면 이 화면부터 다시 나온다.
  Future<void> _cancel() async {
    context.go(AppRoutes.login);
    await ref.read(authRepositoryProvider).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        appBar: AppAppBar(onBack: _cancel),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  Text(
                    '거의 다 됐어요',
                    style: AppTextStyles.h1.copyWith(letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '리그 참가와 랭킹에 쓰일 정보를 입력해주세요',
                    style: AppTextStyles.bodySm.copyWith(color: sub),
                  ),
                  const SizedBox(height: 32),
                  AppTextField(
                    controller: _usernameCtrl,
                    hint: '닉네임',
                    maxLength: 20,
                    prefixIcon: const Icon(LucideIcons.user, size: AppIconSize.md),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return '닉네임을 입력해주세요';
                      if (v.trim().length < 2) return '2자 이상 입력해주세요';
                      if (v.trim().length > 20) return '20자 이하로 입력해주세요';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _realNameCtrl,
                    hint: _realNameOptional ? '실명 (선택)' : '실명',
                    maxLength: 30,
                    prefixIcon: const Icon(LucideIcons.badgeCheck, size: AppIconSize.md),
                    helperText: '리그 시상 때 본인 확인용이며 다른 회원에게 공개되지 않아요',
                    validator: (v) {
                      final t = v?.trim() ?? '';
                      if (t.isEmpty) return _realNameOptional ? null : '실명을 입력해주세요';
                      if (t.length < 2) return '2자 이상 입력해주세요';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '생년월일 · 성별',
                    style: AppTextStyles.bodySm.copyWith(color: sub),
                  ),
                  const SizedBox(height: 8),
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
                    onAgreeTerms: (v) => setState(() => _agreeTerms = v ?? false),
                    onAgreePrivacy: (v) => setState(() => _agreePrivacy = v ?? false),
                    onAgreeAge: (v) => setState(() => _agreeAge = v ?? false),
                    onAgreeMarketing: (v) => setState(() => _agreeMarketing = v ?? false),
                    onTapTerms: () => context.push(AppRoutes.terms),
                    onTapPrivacy: () => context.push(AppRoutes.privacy),
                  ),
                  const SizedBox(height: 24),
                  AppButton(
                    label: '시작하기',
                    fullWidth: true,
                    onPressed: _loading ? null : _submit,
                    loading: _loading,
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
