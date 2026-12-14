import 'package:flutter/foundation.dart';

import 'capture_target.dart';
import 'catch_box_item.dart';
import 'catch_box_store.dart';
import 'catch_submit_repository.dart';

/// 보관함에서 지운다. 올리는 중이면 지우지 않고 false.
///
/// 이미 올려 둔 사진이 있으면, 서버에 그 촬영으로 된 글이 없을 때만 사진도
/// 지운다. 글을 만든 응답만 잃은 경우(실패로 보이지만 글은 있음) 사진을
/// 지우면 그 글이 깨진다. 확인하지 못하면(인터넷 없음) 사진은 남긴다.
Future<bool> deleteCatchBoxItem(
  CatchBoxStore store,
  CatchSubmitApi api,
  CatchBoxItem item,
) async {
  final removed = await store.removeIf(
      item, (cur) => cur.status != CatchBoxStatus.uploading);
  if (removed == null) {
    // 이미 없으면 지운 것과 같다. 올리는 중이라 못 지웠으면 false.
    return !(await store.list(item.userId)).any((i) => i.id == item.id);
  }
  final url = removed.uploadedImageUrl;
  if (url == null) return true;
  try {
    if (await api.isCaptureSaved(removed.id)) return true;
  } catch (e) {
    debugPrint('[CatchBox] 올린 사진을 지워도 되는지 확인 못함, 남김: $e');
    return true;
  }
  await api.discardPhoto(url);
  return true;
}

/// 마감·참가 문제로 거절된 리그 조과를 개인 기록으로 남긴다: 개인 기록
/// 대기로 바꾸고 다시 보낼 수 있게 한다. 그 사이 지워졌으면 null.
Future<CatchBoxItem?> keepAsPersonal(
    CatchBoxStore store, CatchBoxItem item) {
  return store.update(
    item,
    (cur) => cur.retarget(const CaptureTarget.personal()).copyWith(
          status: CatchBoxStatus.queued,
          rejectReason: null,
          attempts: 0,
          nextAttemptAt: null,
        ),
  );
}

/// 입력값이 거절된 항목을 입력 전으로 되돌린다. 그 사이 지워졌으면 null.
Future<CatchBoxItem?> reopenForInput(
    CatchBoxStore store, CatchBoxItem item) {
  return store.update(
    item,
    (cur) => cur.copyWith(
      status: CatchBoxStatus.draft,
      rejectReason: null,
      attempts: 0,
      nextAttemptAt: null,
    ),
  );
}
