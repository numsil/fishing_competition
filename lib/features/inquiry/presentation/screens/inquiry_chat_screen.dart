import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../data/inquiry_repository.dart';

/// 문의 하나를 읽고 답하는 화면.
///
/// 답장은 `NAKSTAR 관리자` 이름으로 나간다 — 사용자에게는 운영자 개인
/// 이름이 보이지 않는다. 그래서 운영자 쪽 말풍선도 '관리자' 로 표시한다.
class InquiryChatScreen extends ConsumerStatefulWidget {
  const InquiryChatScreen({super.key, required this.thread});

  final InquiryThread thread;

  @override
  ConsumerState<InquiryChatScreen> createState() => _InquiryChatScreenState();
}

class _InquiryChatScreenState extends ConsumerState<InquiryChatScreen> {
  final _ctrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(inquiryRepositoryProvider)
          .reply(widget.thread.conversationId, text);
      _ctrl.clear();
      // 서버가 메시지 저장과 대화방 갱신을 한 번에 하므로, 여기서 할 일은
      // 다시 읽어 오는 것뿐이다.
      ref.invalidate(inquiryMessagesProvider(widget.thread.conversationId));
      ref.invalidate(inquiryThreadsProvider);
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(context, actionErrorText(e, failed: '보내지 못했어요.'));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = context.isDark ? AppColors.bg : AppColors.lightBg;
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final messages =
        ref.watch(inquiryMessagesProvider(widget.thread.conversationId));

    return Scaffold(
      backgroundColor: bg,
      appBar: AppAppBar(title: widget.thread.username),
      body: Column(
        children: [
          Expanded(
            child: messages.when(
              skipLoadingOnReload: true,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    loadErrorText(e, subject: '문의').title,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body.copyWith(color: sub),
                  ),
                ),
              ),
              data: (list) => ListView.builder(
                reverse: true,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                itemCount: list.length,
                itemBuilder: (context, i) =>
                    _bubble(context, list[list.length - 1 - i], sub),
              ),
            ),
          ),
          _composer(context, sub),
        ],
      ),
    );
  }

  Widget _bubble(BuildContext context, InquiryMessage m, Color sub) {
    final mine = m.fromOperator;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment:
            mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.75,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: mine
                  ? context.accentColor
                  : (context.isDark ? AppColors.surface2 : AppColors.lightDivider),
              borderRadius: AppRadius.brLg,
            ),
            child: Text(
              m.content,
              style: AppTextStyles.body.copyWith(
                color: mine
                    ? AppColors.onAccent
                    : (context.isDark
                        ? AppColors.textPrimary
                        : AppColors.lightText),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            mine ? '관리자' : widget.thread.username,
            style: AppTextStyles.bodySm.copyWith(color: sub),
          ),
        ],
      ),
    );
  }

  Widget _composer(BuildContext context, Color sub) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            Expanded(
              child: AppTextField(
                controller: _ctrl,
                hint: '답장을 입력하세요',
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 8),
            AppTappable(
              onTap: _sending ? null : _send,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.accentColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _sending ? LucideIcons.loader : LucideIcons.send,
                  size: AppIconSize.md,
                  color: AppColors.onAccent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
