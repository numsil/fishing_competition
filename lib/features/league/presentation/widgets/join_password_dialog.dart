import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';

/// 비공개 리그의 참가 비밀번호를 묻는다. 취소하면 null.
Future<String?> showJoinPasswordDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => const _JoinPasswordDialog(),
  );
}

class _JoinPasswordDialog extends StatefulWidget {
  const _JoinPasswordDialog();

  @override
  State<_JoinPasswordDialog> createState() => _JoinPasswordDialogState();
}

class _JoinPasswordDialogState extends State<_JoinPasswordDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final pw = _ctrl.text.trim();
    if (pw.isEmpty) return;
    Navigator.of(context).pop(pw);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('참가 비밀번호'),
      content: AppTextField(
        controller: _ctrl,
        hint: '호스트에게 받은 비밀번호',
        autofocus: true,
        maxLength: 20,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        AppButton(
          label: '취소',
          variant: AppButtonVariant.ghost,
          fullWidth: false,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: '참가',
          fullWidth: false,
          onPressed: _submit,
        ),
      ],
    );
  }
}

/// 서버가 돌려준 코드를 사람이 읽을 문장으로.
///
/// 코드를 그대로 보여 주면 `not_recruiting` 같은 글자가 사용자에게 뜬다.
String joinPasswordMessage(String code) {
  switch (code) {
    case 'wrong':
      return '비밀번호가 맞지 않아요.';
    case 'full':
      return '정원이 다 찼어요.';
    case 'not_recruiting':
      return '이미 시작했거나 끝난 리그예요.';
    case 'no_password':
      // 비번 없이 만들어진 옛 비공개 리그. 지금은 개설할 때 비번이
      // 필수라 새로 생기지 않는다.
      return '아직 참가 비밀번호가 없는 리그예요. 개설자에게 문의해주세요.';
    case 'not_found':
      return '리그를 찾을 수 없어요.';
    case 'already':
      return '이미 참가 중이에요.';
    case 'joined':
      return '참가했습니다!';
    default:
      return '참가하지 못했어요. 잠시 뒤 다시 시도해주세요.';
  }
}
