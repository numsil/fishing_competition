import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/capture_clock.dart';
import '../../../core/utils/banned_error_handler.dart';
import '../../../core/utils/placemark_text.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/data/profile_repository.dart';
import 'catch_box_item.dart';
import 'catch_box_store.dart';
import 'catch_box_uploader.dart';
import 'catch_submit_repository.dart';
import 'gallery_copy.dart';
import 'league_end_reminder.dart';

part 'catch_box_providers.g.dart';

@Riverpod(keepAlive: true)
CatchBoxStore catchBoxStore(CatchBoxStoreRef ref) => CatchBoxStore();

/// 테스트에서 가짜로 바꿔 끼울 수 있게 인터페이스로 낸다.
@Riverpod(keepAlive: true)
CatchSubmitApi catchSubmitRepository(CatchSubmitRepositoryRef ref) =>
    CatchSubmitRepository(Supabase.instance.client);

@Riverpod(keepAlive: true)
CatchBoxUploader catchBoxUploader(CatchBoxUploaderRef ref) => CatchBoxUploader(
      store: ref.watch(catchBoxStoreProvider),
      api: ref.watch(catchSubmitRepositoryProvider),
      clock: const PlatformMonotonicClock(),
      // 사본에 넣을 @고유 이름을 묻는 곳. 기억은 사본 쪽이 3분 한다.
      // 클라이언트는 부를 때 읽는다 — 아래 currentUserId 와 같은 방식.
      gallery: WatermarkGalleryCopier(
        userKeyOf: (userId) =>
            ProfileRepository(Supabase.instance.client).getUserKey(userId),
      ),
      geocode: reverseGeocodeText,
      currentUserId: () => Supabase.instance.client.auth.currentUser?.id,
    );

/// 리그 종료 알림 예약기. 앱에 하나만 둔다 — 화면이 다시 만들어져도
/// 예약·취소가 한 줄로 이어진다. 테스트에서 가짜로 바꿔 끼운다.
@Riverpod(keepAlive: true)
LeagueEndReminderScheduler leagueEndReminderScheduler(
        LeagueEndReminderSchedulerRef ref) =>
    LeagueEndReminderScheduler();

/// 지금 계정의 보관함 목록. 처음 한 번, 그리고 보관함이 바뀔 때마다.
///
/// ref.watch 는 빌드 안에서 바로 부른다 (async* 본문 안에서 부르면 다시
/// 빌드될 때 로그인 상태 구독이 잠깐 끊겨 목록이 비었다 찼다 한다).
@riverpod
Stream<List<CatchBoxItem>> catchBoxItems(CatchBoxItemsRef ref) {
  final uid = ref.watch(
      authStateProvider.select((a) => a.valueOrNull?.session?.user.id));
  if (uid == null) return Stream.value(const []);
  return _watchBox(ref.watch(catchBoxStoreProvider), uid);
}

/// 먼저 변경을 구독한 뒤 읽는다: 읽는 사이에 생긴 변경도 놓치지 않는다.
/// 읽는 중에 또 바뀌면 끝난 뒤 한 번 더 읽는다 (순서가 뒤집히지 않게).
Stream<List<CatchBoxItem>> _watchBox(CatchBoxStore store, String uid) {
  late final StreamController<List<CatchBoxItem>> out;
  StreamSubscription<void>? changes;
  var reading = false;
  var dirty = false;

  Future<void> refresh() async {
    if (reading) {
      dirty = true;
      return;
    }
    reading = true;
    try {
      do {
        dirty = false;
        final items = await store.list(uid);
        if (!out.hasListener) return;
        out.add(items);
      } while (dirty);
    } catch (e, st) {
      if (out.hasListener) out.addError(e, st);
    } finally {
      reading = false;
    }
  }

  out = StreamController<List<CatchBoxItem>>(
    onListen: () {
      changes = store.changes.listen((_) => refresh());
      refresh();
    },
    onCancel: () => changes?.cancel(),
  );
  return out.stream;
}

/// "보낼 수 있으면 지금 보내라". 앱 시작·복귀·촬영 직후 등에서 부른다.
///
/// ref 는 부르는 순간에만 읽는다. 그래서 업로드가 끝나기 전에 화면이
/// 닫혀도 안전하다. 정지 계정이면 로그아웃 처리로 넘기고 null.
Future<UploadRunResult?> kickCatchBoxUpload(
  WidgetRef ref, {
  String? userId,
  bool force = false,
}) async {
  final uploader = ref.read(catchBoxUploaderProvider);
  final uid = userId ?? ref.read(currentUserProvider)?.id;
  if (uid == null) return null;
  try {
    return await uploader.run(uid, force: force);
  } catch (e) {
    if (!await handleIfBanned(e)) {
      debugPrint('[CatchBox] 업로드 실행 실패: $e');
    }
    return null;
  }
}
