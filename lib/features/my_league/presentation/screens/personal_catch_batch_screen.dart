import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/services/location_consent_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/utils/measure_input.dart';
import '../../../../core/utils/placemark_text.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../catch_box/data/catch_box_item.dart';
import '../../../catch_box/data/catch_box_providers.dart';
import '../../../catch_box/presentation/widgets/catch_box_photo.dart';
import '../../../catch_box/presentation/widgets/catch_input_parts.dart';
import '../../../catch_box/presentation/widgets/catch_photo_zoom.dart';

/// 연속으로 찍은 여러 장을 개인 기록으로 한 번에 입력한다.
///
/// 개인 기록은 사진 1장 = 글 1건 = 점수 1건이므로 길이는 사진마다 받고,
/// 같은 출조로 보고 위치 글자·메모는 전체에 공통으로 붙인다. 좌표는
/// 사진마다 찍을 때 잡은 값을 그대로 둔다.
/// 길이를 적지 않은 사진은 보관함에 입력 전으로 남는다.
class PersonalCatchBatchScreen extends ConsumerStatefulWidget {
  const PersonalCatchBatchScreen({
    super.key,
    required this.items,
    this.geocode = reverseGeocodeText,
  });

  /// 보관함에 들어간 개인 기록 사진들.
  final List<CatchBoxItem> items;

  /// 좌표 → 주소 글자. 테스트에서 바꿔 끼운다.
  final Future<String?> Function(double lat, double lng) geocode;

  @override
  ConsumerState<PersonalCatchBatchScreen> createState() =>
      _PersonalCatchBatchScreenState();
}

class _CatchEntry {
  _CatchEntry(this.item);

  final CatchBoxItem item;
  final TextEditingController lengthCtrl = TextEditingController();

  double? get length => parseMeasure(lengthCtrl.text);

  /// 아직 길이를 안 적은 사진. 비워 두면 그냥 건너뛴다.
  bool get isBlank => lengthCtrl.text.trim().isEmpty;

  /// 적긴 적었는데 값이 이상한 사진(쉼표 사고로 10배가 됐거나 오타).
  /// 이건 조용히 건너뛰면 안 된다 — 사진이 통째로 안 올라가 버린다.
  String? get error => isBlank ? null : measureRangeError(length, isWeight: false);

  bool get isReady => !isBlank && error == null;

  void dispose() => lengthCtrl.dispose();
}

class _PersonalCatchBatchScreenState
    extends ConsumerState<PersonalCatchBatchScreen> {
  late final List<_CatchEntry> _entries;
  final _locationCtrl = TextEditingController();
  final _captionCtrl = TextEditingController();

  /// 찍을 때 좌표를 못 잡은 사진에만 쓰는 지금 위치.
  double? _capturedLat;
  double? _capturedLng;
  bool _fetchingLocation = false;

  /// 장소 칸에 글자가 한 번이라도 보였거나 앞서 정한 값이 있으면 true.
  /// 그 뒤 비어 있으면 '주소 없이'('')로 저장한다(개인 기록 화면과 같음).
  late bool _locationDecided;

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _entries = widget.items.map(_CatchEntry.new).toList();
    final first = widget.items.isEmpty ? null : widget.items.first;
    _locationDecided = first?.location != null;
    _locationCtrl.addListener(_onLocationChanged);
    _locationCtrl.text = first?.location ?? '';
    // 모든 사진에 찍을 때 잡은 좌표가 있으면 위치를 다시 잡지 않고, 첫
    // 사진의 찍은 곳 주소를 채워 보여 준다.
    if (widget.items.any((i) => i.lat == null || i.lng == null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _captureCurrentLocation();
      });
    } else if (first != null && !_locationDecided) {
      _fillAddress(first.lat!, first.lng!);
    }
  }

  void _onLocationChanged() {
    if (_locationCtrl.text.trim().isNotEmpty) _locationDecided = true;
  }

  /// 찍은 곳 주소를 장소 칸에 채운다(인터넷이 될 때). 그새 사용자가 칸을
  /// 건드렸으면 덮어쓰지 않는다.
  Future<void> _fillAddress(double lat, double lng) async {
    final text = await widget.geocode(lat, lng);
    if (!mounted || text == null || text.isEmpty || _locationDecided) return;
    _locationCtrl.text = text;
  }

  @override
  void dispose() {
    for (final e in _entries) {
      e.dispose();
    }
    _locationCtrl.dispose();
    _captionCtrl.dispose();
    super.dispose();
  }

  int get _readyCount => _entries.where((e) => e.isReady).length;

  Future<void> _captureCurrentLocation() async {
    if (_fetchingLocation) return;
    // 위치정보법: 시스템 권한과 별개로 앱 차원의 명시적 동의 필요 (1회)
    final agreed = await LocationConsentService.ensureAgreed(context);
    if (!agreed) return;
    setState(() => _fetchingLocation = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) AppSnackBar.warning(context, '위치 서비스를 켜 주세요');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) AppSnackBar.warning(context, '위치 권한이 꺼져 있어요');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      _capturedLat = pos.latitude;
      _capturedLng = pos.longitude;
      if (_locationCtrl.text.trim().isEmpty) {
        final text = await widget.geocode(pos.latitude, pos.longitude);
        if (text != null) _locationCtrl.text = text;
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '현재 위치를 가져오지 못했어요.'));
    } finally {
      if (mounted) setState(() => _fetchingLocation = false);
    }
  }

  Future<void> _submit() async {
    // 값이 이상한 칸이 하나라도 있으면 먼저 알려 준다. 그냥 건너뛰면
    // 사용자는 사진이 올라간 줄 알고 화면을 떠난다.
    final badError = _entries
        .map((e) => e.error)
        .firstWhere((e) => e != null, orElse: () => null);
    if (badError != null) {
      AppSnackBar.warning(context, badError);
      return;
    }

    final targets = _entries.where((e) => e.isReady).toList();
    if (targets.isEmpty) {
      AppSnackBar.warning(context, '길이를 입력한 사진이 없어요');
      return;
    }

    final typed = _locationCtrl.text.trim();
    final location =
        typed.isNotEmpty ? typed : (_locationDecided ? '' : null);
    final caption =
        _captionCtrl.text.trim().isEmpty ? null : _captionCtrl.text.trim();
    final store = ref.read(catchBoxStoreProvider);

    setState(() => _submitting = true);
    var saved = 0;
    for (final entry in targets) {
      final item = entry.item;
      try {
        await store.put(item.copyWith(
          length: entry.length,
          location: location,
          caption: caption,
          lat: item.lat ?? _capturedLat,
          lng: item.lng ?? _capturedLng,
          status: CatchBoxStatus.queued,
          attempts: 0,
          nextAttemptAt: null,
          rejectReason: null,
        ));
        saved++;
      } catch (e) {
        debugPrint('[PersonalCatchBatch] 보관함 저장 실패: $e');
      }
    }

    if (!mounted) return;
    setState(() => _submitting = false);
    if (saved == 0) {
      AppSnackBar.error(context, '보관함에 저장하지 못했어요. 다시 시도해 주세요.');
      return;
    }
    unawaited(kickCatchBoxUpload(ref, userId: targets.first.item.userId));
    AppSnackBar.success(context, '보관함에 넣었어요. 인터넷이 되면 자동으로 올라가요');
    Navigator.pop(context, true);
  }

  static const _sharedNote = '선택 · 모든 사진에 같이 들어가요';

  /// [index] 사진부터 크게 보며 적는다. 칸은 이 화면 칸을 그대로 쓰므로
  /// 닫은 뒤 다시 그려 아래 버튼의 장수를 맞춘다.
  Future<void> _zoom(int index) async {
    await openCatchPhotoZoom(
      context,
      items: [for (final e in _entries) e.item],
      controllers: [for (final e in _entries) e.lengthCtrl],
      initialIndex: index,
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final ready = _readyCount;
    return Scaffold(
      appBar: AppAppBar(
        leadingIcon: LucideIcons.x,
        leadingSemanticLabel: '닫기',
        titleWidget: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '조과 ${_entries.length}장 등록',
              style: AppTextStyles.h3.copyWith(color: AppColors.textPrimary),
            ),
            Text(
              '개인 기록',
              style: AppTextStyles.bodySm.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      // 등록 버튼은 아래 하나. 본문 끝에 두어 키보드가 올라오면 바로 위에 붙는다.
      body: Column(
        children: [
          Expanded(
            child: AbsorbPointer(
              absorbing: _submitting,
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.md,
                  AppSpacing.xl,
                  AppSpacing.xxxl,
                ),
                children: [
                  for (var i = 0; i < _entries.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.lg),
                    _EntryRow(
                      entry: _entries[i],
                      onPhotoTap: () => _zoom(i),
                      onChanged: () => setState(() {}),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    '사진을 누르면 크게 보여요. 길이를 안 적은 사진은 보관함에 남아요.',
                    style: AppTextStyles.bodySm.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.huge),
                  const CatchInputLabel('장소', note: _sharedNote),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _locationCtrl,
                    hint: '예) 대호만',
                    prefixIcon: const Icon(
                      LucideIcons.mapPin,
                      size: AppIconSize.md,
                      color: AppColors.textSecondary,
                    ),
                    // 지금 위치는 찍을 때 좌표를 못 잡은 사진에만 쓰인다(위 _submit).
                    suffixIcon: CatchLocateButton(
                      fetching: _fetchingLocation,
                      onTap: _captureCurrentLocation,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  const CatchInputLabel('메모', note: _sharedNote),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _captionCtrl,
                    hint: '쓴 루어, 물때 같은 걸 적어 두세요',
                    maxLines: 3,
                  ),
                ],
              ),
            ),
          ),
          CatchInputSubmitBar(
            label: ready == 0 ? '길이를 입력해 주세요' : '$ready장 등록하기',
            loading: _submitting,
            onPressed: ready == 0 || _submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}

/// 사진 한 장 줄: 사진(누르면 그 사진부터 크게 보며 적기) + 길이 칸.
/// 목록에서 빼는 버튼은 없다 — 안 적은 사진은 보관함에 그대로 남는다.
class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.entry,
    required this.onPhotoTap,
    required this.onChanged,
  });

  static const double _thumb = 52;

  final _CatchEntry entry;
  final VoidCallback onPhotoTap;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AppTappable(
          onTap: onPhotoTap,
          radius: AppRadius.brSm,
          child: ClipRRect(
            borderRadius: AppRadius.brSm,
            child: CatchBoxPhoto(
              item: entry.item,
              width: _thumb,
              height: _thumb,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: AppTextField(
            controller: entry.lengthCtrl,
            hint: '길이',
            unit: 'cm',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: measureInputFormatters(),
            onChanged: (_) => onChanged(),
          ),
        ),
      ],
    );
  }
}
