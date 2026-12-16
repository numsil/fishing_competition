import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/services/catch_camera_service.dart';
import '../../../core/utils/image_compress.dart';
import '../../../core/utils/load_error_text.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../auth/data/auth_repository.dart';
import '../../league/presentation/screens/league_catch_screen.dart';
import '../data/capture_location.dart';
import '../data/capture_target.dart';
import '../data/catch_box_item.dart';
import '../data/catch_box_providers.dart';
import '../data/catch_box_store.dart';
import '../data/my_league_cache.dart';
import 'capture_saved_sheet.dart';
import 'capture_target_sheet.dart';

/// 낚스타 카메라로 찍는 공통 흐름 (스펙 §5-5).
///
/// 찍은 사진은 곧바로 보관함에 들어간다. 저장됨 시트에서 더 찍거나(한 장 더),
/// 들어갈 곳을 바꾸거나(바꾸기), 길이를 넣으러 가거나(길이 입력), 그냥
/// 끝낼 수 있다(완료). 길이를 넣지 않은 사진은 보관함에 남는다.
///
/// 들어갈 곳: [target] 이 있으면 그것. 없으면 진행 중인 내 리그(폰에 저장해
/// 둔 정보로 고른다), 그것도 없으면 개인 기록. [chooseTarget] 이면 찍기 전에
/// 고르게 한다.
///
/// 첫 장에서 카메라를 취소하면 끝난다. "한 장 더" 뒤에 취소하면 이미 찍은
/// 사진의 저장됨 시트로 돌아간다.
Future<void> startCaptureFlow(
  BuildContext context,
  WidgetRef ref, {
  CaptureTarget? target,
  bool chooseTarget = false,
}) async {
  // 화면이 닫혀도 찍은 사진은 보관함에 넣도록 먼저 읽어 둔다.
  final store = ref.read(catchBoxStoreProvider);
  final uid = ref.read(currentUserProvider)?.id;
  if (uid == null) return;

  final now = DateTime.now();
  final cached = await const MyLeagueCache().load(uid);
  if (!context.mounted) return;
  final candidates = captureCandidates(cached, now);
  // 리그 화면에서 시작했으면, 폰에 저장해 둔 목록에 없어도 그 리그로
  // 되돌아갈 수 있어야 한다.
  final extra = [
    if (target != null && target.kind == CatchKind.league) target,
  ];

  CaptureTarget current;
  if (target != null) {
    current = target;
  } else {
    final live = pickCaptureLeague(cached, now);
    current = live != null
        ? CaptureTarget.league(live)
        : const CaptureTarget.personal();
    if (chooseTarget) {
      final picked = await showCaptureTargetSheet(context,
          candidates: candidates, current: current);
      if (picked == null || !context.mounted) return;
      current = picked;
    }
  }

  var shots = <CatchBoxItem>[];
  var shoot = true;
  while (true) {
    if (!context.mounted) return;
    if (shoot) {
      final shot = await _shoot(context, store, uid, current);
      if (!context.mounted) return;
      if (shot != null) {
        shots.add(shot);
      } else if (shots.isEmpty) {
        return;
      }
    }

    final action =
        await showCaptureSavedSheet(context, target: current, shots: shots);
    if (!context.mounted) return;

    if (action == CaptureSheetAction.another) {
      shoot = true;
      continue;
    }
    if (action == CaptureSheetAction.changeTarget) {
      shoot = false;
      final picked = await showCaptureTargetSheet(context,
          candidates: candidates, current: current, extra: extra);
      if (!context.mounted) return;
      if (picked == null) continue;
      current = picked;
      shots = await retargetShots(store, shots, picked);
      if (picked.kind == CatchKind.personal) {
        for (final s in shots) {
          unawaited(attachCaptureLocation(
              store, s, () => captureLocationIfAllowed(userId: uid)));
        }
      }
      if (shots.isEmpty || !context.mounted) return;
      continue;
    }
    if (action == CaptureSheetAction.input) {
      final drafts = await _currentDrafts(store, uid, shots);
      if (!context.mounted) return;
      if (drafts.isNotEmpty) await openCatchInput(context, drafts);
    }
    return; // 길이 입력을 마쳤거나, 완료, 또는 시트를 닫음
  }
}

/// 입력 전 사진의 길이(무게)를 넣는 화면을 연다. 보관함 화면도 쓴다.
///
/// 리그 사진은 한 장씩 차례로 연다. 하나를 등록하지 않고 닫으면 거기서
/// 멈춘다(나머지는 보관함에 남는다). 개인 기록은 1장이면 개인 입력 화면,
/// 여러 장이면 묶음 입력 화면.
Future<void> openCatchInput(
    BuildContext context, List<CatchBoxItem> drafts) async {
  final league = [
    for (final d in drafts)
      if (d.kind == CatchKind.league) d
  ];
  final personal = [
    for (final d in drafts)
      if (d.kind == CatchKind.personal) d
  ];

  for (final d in league) {
    final done = await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => LeagueCatchScreen(item: d),
      ),
    );
    if (done != true || !context.mounted) return;
  }

  if (personal.isEmpty) return;
  if (personal.length == 1) {
    await context.push(AppRoutes.personalCatch, extra: personal.single);
  } else {
    await context.push(AppRoutes.personalCatchBatch, extra: personal);
  }
}

/// 이번 흐름에서 찍은 사진 가운데 아직 입력 전인 것을 [to] 로 옮긴다.
///
/// 들고 있던 옛 사본이 아니라 지금 저장된 내용을 바꿔 쓰고, 그 사이 지워진
/// 사진은 되살리지 않고 목록에서 뺀다. 리그로 옮기면 찍은 곳 좌표를 지운다:
/// 좌표는 개인 기록에만 남긴다(스펙 §5-4, 리그 조과는 위치를 보내지 않는다).
Future<List<CatchBoxItem>> retargetShots(
  CatchBoxStore store,
  List<CatchBoxItem> shots,
  CaptureTarget to,
) async {
  final out = <CatchBoxItem>[];
  for (final s in shots) {
    final next = await store.update(s, (cur) {
      if (cur.status != CatchBoxStatus.draft) return cur;
      final moved = cur.retarget(to);
      return to.kind == CatchKind.league
          ? moved.copyWith(lat: null, lng: null, location: null)
          : moved;
    });
    if (next != null) out.add(next);
  }
  return out;
}

/// 찍은 곳 좌표를 붙인다. 흐름은 이것을 기다리지 않는다.
///
/// 좌표는 몇 초 늦게 올 수 있다. 그때 저장된 내용을 보고, 아직 개인 기록이고
/// 좌표가 없고 올리는 중이 아닐 때만 붙인다. 그 사이 지워졌으면 되살리지
/// 않는다.
Future<void> attachCaptureLocation(
  CatchBoxStore store,
  CatchBoxItem item,
  Future<({double lat, double lng})?> Function() locate,
) async {
  try {
    final at = await locate();
    if (at == null) return;
    await store.update(
      item,
      (cur) => cur.kind == CatchKind.personal &&
              cur.lat == null &&
              cur.status != CatchBoxStatus.uploading
          ? cur.copyWith(lat: at.lat, lng: at.lng)
          : cur,
    );
  } catch (e) {
    debugPrint('[CaptureFlow] 찍은 곳 좌표를 붙이지 못함: $e');
  }
}

/// 보관함에 넣지 못했을 때 보여 줄 말. 저장 공간이 꽉 찼으면 이유와 할 일을
/// 말한다(2026-12-16).
String catchBoxAddErrorText(Object error) => isDiskFull(error)
    ? '저장 공간이 부족해서 사진을 넣지 못했어요. 폰 저장 공간을 비워 주세요.'
    : '사진을 보관함에 넣지 못했어요.';

/// 보관함에 넣은 사진의 가로세로 비율을 재서 적는다. 못 재면 그대로 둔다.
Future<CatchBoxItem> attachAspectRatio(
  CatchBoxStore store,
  CatchBoxItem item, {
  Future<double> Function(File photo) measure = getAspectRatioForUpload,
}) async {
  try {
    final ratio = await measure(await store.photoOf(item));
    return await store.update(
            item, (cur) => cur.copyWith(aspectRatio: ratio)) ??
        item;
  } catch (e) {
    debugPrint('[CaptureFlow] 사진 비율을 재지 못함: $e');
    return item;
  }
}

/// 한 장 찍어 보관함에 넣는다. 취소했거나 실패하면 null.
Future<CatchBoxItem?> _shoot(
  BuildContext context,
  CatchBoxStore store,
  String uid,
  CaptureTarget target,
) async {
  final CapturedPhoto? shot;
  try {
    shot = await CatchCamera.takePhoto(
      kind: target.kind,
      leagueId: target.leagueId,
    );
  } catch (e) {
    if (context.mounted) {
      AppSnackBar.error(
          context, actionErrorText(e, failed: '카메라를 열지 못했어요.'));
    }
    return null;
  }
  if (shot == null) return null;

  // 찍은 사진은 곧바로 보관함에 넣는다. 비율 재기는 넣은 다음에 — 그 사이
  // 앱이 꺼져도 사진이 남게 (2026-12-16).
  final CatchBoxItem added;
  try {
    added = await store.add(
      userId: uid,
      target: target,
      photo: shot.file,
      stamp: shot.stamp,
    );
  } catch (e) {
    debugPrint('[CaptureFlow] 보관함에 넣기 실패: $e');
    if (context.mounted) {
      AppSnackBar.error(context, catchBoxAddErrorText(e));
    }
    return null;
  }
  final item = await attachAspectRatio(store, added);
  if (target.kind == CatchKind.personal) {
    unawaited(attachCaptureLocation(
        store, item, () => captureLocationIfAllowed(userId: uid)));
  }
  return item;
}

/// 이번에 찍은 사진 가운데 지금도 입력 전인 것. 최신 내용(붙은 좌표,
/// 바뀐 대상)으로 읽는다.
Future<List<CatchBoxItem>> _currentDrafts(
    CatchBoxStore store, String uid, List<CatchBoxItem> shots) async {
  final byId = {for (final i in await store.list(uid)) i.id: i};
  return [
    for (final s in shots)
      if (byId[s.id]?.status == CatchBoxStatus.draft) byId[s.id]!
  ];
}
