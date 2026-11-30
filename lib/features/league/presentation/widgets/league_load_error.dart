import 'package:flutter/material.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../data/league_repository.dart';

/// 리그를 못 불러왔을 때 보여 줄 두 줄.
///
/// 서버 예외 문장을 그대로 띄우면 사용자는
/// `PostgrestException(message: Cannot coerce the result to a single JSON
/// object, code: PGRST116...)` 를 읽게 된다. 무슨 일이 일어났는지도,
/// 무엇을 하면 되는지도 알 수 없는 글이다.
@visibleForTesting
({String title, String hint}) leagueLoadErrorText(Object error) {
  if (error is LeagueNotFoundException) {
    return (
      title: '리그를 찾을 수 없어요',
      hint: '지워졌거나 비공개로 바뀌었을 수 있어요.',
    );
  }

  final s = error.toString();
  // PostgREST 는 행이 0개일 때도 같은 뜻의 오류를 던진다. 리포지토리를
  // 거치지 않고 올라온 경우까지 받아낸다.
  if (s.contains('PGRST116') || s.contains('0 rows')) {
    return (
      title: '리그를 찾을 수 없어요',
      hint: '지워졌거나 비공개로 바뀌었을 수 있어요.',
    );
  }
  if (s.contains('SocketException') ||
      s.contains('Failed host lookup') ||
      s.contains('ClientException')) {
    return (
      title: '연결이 끊겼어요',
      hint: '네트워크를 확인하고 다시 시도해주세요.',
    );
  }
  return (
    title: '리그를 불러오지 못했어요',
    hint: '잠시 뒤 다시 시도해주세요.',
  );
}

/// 리그 상세·관리 화면이 실패했을 때의 화면 한 장.
class LeagueLoadError extends StatelessWidget {
  const LeagueLoadError({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final text = leagueLoadErrorText(error);
    return Scaffold(
      appBar: const AppAppBar(),
      body: EmptyState(
        message: text.title,
        subMessage: text.hint,
        subColor:
            context.isDark ? AppColors.textSecondary : AppColors.lightTextSub,
      ),
    );
  }
}
