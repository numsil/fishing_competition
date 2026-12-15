import 'package:flutter/foundation.dart';

import 'capture_target.dart';
import 'catch_box_item.dart';
import 'catch_box_store.dart';
import 'catch_submit_repository.dart';

/// 여러 장 지우기의 결과. [deleted] 는 이번에 지운 장수, [busy] 는 올리는
/// 중이라 남긴 장수다. 그사이 올라가 이미 없던 사진은 어느 쪽에도 세지
/// 않는다. [cleanup] 은 서버 사진 정리로, 기다리지 않아도 되고 예외를 내지
/// 않는다.
typedef CatchBoxDeleteResult = ({int deleted, int busy, Future<void> cleanup});

/// 보관함에서 [items] 를 지운다. 올리는 중인 사진은 남긴다 — 업로드와
/// 겹치면 글은 생기고 사진만 지워질 수 있다. 한 장 지우기도 이 길이다.
///
/// 폰에서 지우기가 끝나면 바로 돌아온다(신호가 약해도 화면이 멈추지 않게).
/// 이미 올려 둔 사진은 그다음 [CatchBoxDeleteResult.cleanup] 에서, 서버에
/// 그 촬영으로 된 글이 없는 것만 지운다. 글을 만든 응답만 잃은 경우(실패로
/// 보이지만 글은 있음) 사진을 지우면 그 글이 깨진다. 확인하지 못하면(인터넷
/// 없음) 사진은 남긴다. 여러 장이어도 서버에는 묻기 한 번, 지우기 한 번이다.
Future<CatchBoxDeleteResult> deleteCatchBoxItems(
  CatchBoxStore store,
  CatchSubmitApi api,
  List<CatchBoxItem> items,
) async {
  final removed = <CatchBoxItem>[];
  var busy = 0;
  for (final item in items) {
    var uploading = false;
    final r = await store.removeIf(item, (cur) {
      uploading = cur.status == CatchBoxStatus.uploading;
      return !uploading;
    });
    if (r != null) {
      removed.add(r);
    } else if (uploading) {
      busy++;
    }
  }
  return (
    deleted: removed.length,
    busy: busy,
    cleanup: _discardOrphanPhotos(api, removed),
  );
}

/// 지운 항목 중 사진을 올려 두었고 서버에 글이 없는 것의 사진을 지운다.
Future<void> _discardOrphanPhotos(
    CatchSubmitApi api, List<CatchBoxItem> removed) async {
  final uploaded = [
    for (final r in removed)
      if (r.uploadedImageUrl != null) r,
  ];
  if (uploaded.isEmpty) return;
  try {
    final saved = await api.savedCaptureIds([for (final r in uploaded) r.id]);
    final orphans = [
      for (final r in uploaded)
        if (!saved.contains(r.id)) r.uploadedImageUrl!,
    ];
    if (orphans.isNotEmpty) await api.discardPhotos(orphans);
  } catch (e) {
    debugPrint('[CatchBox] 올린 사진을 지워도 되는지 확인 못함, 남김: $e');
  }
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
