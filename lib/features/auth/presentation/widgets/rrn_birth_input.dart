import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';

typedef BirthGender = ({DateTime birth, String gender});

/// 주민번호 앞 7자리 파싱.
/// 반환: (birth, gender 'M'|'F') 또는 null (형식 오류).
/// 코드: 1·5(남 19xx), 2·6(여 19xx), 3·7(남 20xx), 4·8(여 20xx)
BirthGender? parseRrn(String s) {
  if (s.length != 7) return null;
  if (!RegExp(r'^\d{7}$').hasMatch(s)) return null;
  final yy = int.parse(s.substring(0, 2));
  final mm = int.parse(s.substring(2, 4));
  final dd = int.parse(s.substring(4, 6));
  final code = int.parse(s.substring(6, 7));

  int year;
  String gender;
  switch (code) {
    case 1:
    case 5:
      year = 1900 + yy;
      gender = 'M';
      break;
    case 2:
    case 6:
      year = 1900 + yy;
      gender = 'F';
      break;
    case 3:
    case 7:
      year = 2000 + yy;
      gender = 'M';
      break;
    case 4:
    case 8:
      year = 2000 + yy;
      gender = 'F';
      break;
    default:
      return null;
  }

  if (mm < 1 || mm > 12) return null;
  if (dd < 1 || dd > 31) return null;
  final birth = DateTime(year, mm, dd);
  if (birth.year != year || birth.month != mm || birth.day != dd) {
    return null; // 2월 30일 같은 비정상 날짜
  }
  if (birth.isAfter(DateTime.now())) return null;
  return (birth: birth, gender: gender);
}

bool isUnder14(DateTime birth) {
  final now = DateTime.now();
  final age = now.year -
      birth.year -
      ((now.month < birth.month ||
              (now.month == birth.month && now.day < birth.day))
          ? 1
          : 0);
  return age < 14;
}

/// 생년월일 6자리 + 성별 코드 1자리 입력. 값이 바뀔 때마다 [onChanged] 로
/// 파싱 결과(형식이 틀리면 null)를 알린다. 이메일 가입·구글/애플 가입 화면 공통.
class RrnBirthInput extends StatefulWidget {
  const RrnBirthInput({super.key, required this.onChanged});

  final ValueChanged<BirthGender?> onChanged;

  @override
  State<RrnBirthInput> createState() => _RrnBirthInputState();
}

class _RrnBirthInputState extends State<RrnBirthInput> {
  final _rrnFrontCtrl = TextEditingController(); // 생년월일 6자리
  final _rrnBackCtrl = TextEditingController(); // 성별 코드 1자리
  final _rrnBackFocus = FocusNode();
  BirthGender? _parsed;

  void _onRrnChanged() {
    final combined = '${_rrnFrontCtrl.text}${_rrnBackCtrl.text}';
    // 앞 6자리 채워지면 자동으로 뒷자리로 포커스 이동
    if (_rrnFrontCtrl.text.length == 6 && !_rrnBackFocus.hasFocus) {
      _rrnBackFocus.requestFocus();
    }
    setState(() => _parsed = parseRrn(combined));
    widget.onChanged(_parsed);
  }

  @override
  void dispose() {
    _rrnFrontCtrl.dispose();
    _rrnBackCtrl.dispose();
    _rrnBackFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              flex: 6,
              child: TextFormField(
                controller: _rrnFrontCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: (_) => _onRrnChanged(),
                decoration: const InputDecoration(
                  hintText: '901223',
                  prefixIcon: Icon(LucideIcons.badge, size: AppIconSize.md),
                  counterText: '',
                ),
                validator: (v) {
                  if ((v ?? '').length != 6) return '6자리';
                  return null;
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                '-',
                style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700, color: sub),
              ),
            ),
            SizedBox(
              width: 64,
              child: TextFormField(
                controller: _rrnBackCtrl,
                focusNode: _rrnBackFocus,
                keyboardType: TextInputType.number,
                maxLength: 1,
                textAlign: TextAlign.center,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: (_) => _onRrnChanged(),
                decoration: const InputDecoration(
                  hintText: '1',
                  counterText: '',
                ),
                validator: (v) {
                  if ((v ?? '').isEmpty) return ' ';
                  return null;
                },
              ),
            ),
            // 뒤 6자리 마스킹 표시 (입력 X, 시각적 표시만)
            const SizedBox(width: 6),
            Text(
              '••••••',
              style: AppTextStyles.h3.copyWith(letterSpacing: 2, color: sub),
            ),
          ],
        ),
        // 7자리 다 입력했는데 파싱 실패한 경우에만 에러 표시
        if (_rrnFrontCtrl.text.length == 6 &&
            _rrnBackCtrl.text.length == 1 &&
            _parsed == null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              '올바른 생년월일·성별 코드가 아닙니다',
              style: AppTextStyles.bodySm.copyWith(color: AppColors.danger),
            ),
          ),
        ],
      ],
    );
  }
}
