import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/services/location_consent_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/utils/measure_input.dart';
import '../../../../core/utils/placemark_text.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../catch_box/data/catch_box_item.dart';
import '../../../catch_box/data/catch_box_providers.dart';
import '../../../catch_box/presentation/widgets/catch_input_parts.dart';

/// 개인 기록 한 장 입력. 사진은 이미 보관함에 있고, 여기서 적은 값과 함께
/// "올릴 준비 됨"으로 바꾸면 업로더가 올린다(스펙 §5-3). 길이 없이도 된다.
///
/// 앨범에서 고르는 메뉴와 사진 다시 찍기는 없다(낚스타 카메라 사진만).
class PersonalCatchScreen extends ConsumerStatefulWidget {
  const PersonalCatchScreen({
    super.key,
    required this.item,
    this.geocode = reverseGeocodeText,
  });

  /// 보관함에 들어간 개인 기록 사진.
  final CatchBoxItem item;

  /// 좌표 → 주소 글자. 테스트에서 바꿔 끼운다.
  final Future<String?> Function(double lat, double lng) geocode;

  @override
  ConsumerState<PersonalCatchScreen> createState() => _PersonalCatchScreenState();
}

class _PersonalCatchScreenState extends ConsumerState<PersonalCatchScreen> {
  final _lengthCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _captionCtrl = TextEditingController();
  bool _submitting = false;
  double? _capturedLat;
  double? _capturedLng;
  bool _fetchingLocation = false;

  /// 장소 칸에 글자가 한 번이라도 보였거나(채워 줌·입력) 앞서 정한 값이
  /// 있으면 true. 그 뒤 비어 있으면 '주소 없이'('')로 저장한다. false 로
  /// 비어 있으면(주소를 못 찾음) null 로 두어 올릴 때 업로더가 채운다.
  late bool _locationDecided;

  CatchBoxItem get _item => widget.item;

  @override
  void initState() {
    super.initState();
    final length = _item.length;
    if (length != null) {
      _lengthCtrl.text =
          length == length.roundToDouble() ? '${length.toInt()}' : '$length';
    }
    _locationDecided = _item.location != null;
    _locationCtrl.addListener(_onLocationChanged);
    _locationCtrl.text = _item.location ?? '';
    _captionCtrl.text = _item.caption ?? '';
    // 찍을 때 잡은 좌표가 있으면 그대로 쓴다. 지금 위치는 찍은 곳이 아닐 수
    // 있다. 그 주소를 채워 보여 주고, 못 찾으면 올릴 때 채운다(업로더).
    _capturedLat = _item.lat;
    _capturedLng = _item.lng;
    final lat = _capturedLat;
    final lng = _capturedLng;
    if (lat == null || lng == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _captureCurrentLocation();
      });
    } else if (!_locationDecided) {
      _fillAddress(lat, lng);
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
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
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

  @override
  void dispose() {
    _lengthCtrl.dispose();
    _locationCtrl.dispose();
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // 길이는 나중에 채워도 되는 칸이라 비어 있는 건 통과시키되,
    // 쉼표 사고(42,5 → 425)나 오타로 들어온 값은 여기서 잡는다.
    final lengthVal = parseMeasure(_lengthCtrl.text);
    final lengthErr =
        measureRangeError(lengthVal, isWeight: false, required: false);
    if (lengthErr != null) {
      AppSnackBar.warning(context, lengthErr);
      return;
    }
    final location = _locationCtrl.text.trim();
    final caption = _captionCtrl.text.trim();

    setState(() => _submitting = true);
    try {
      await ref.read(catchBoxStoreProvider).put(_item.copyWith(
            length: lengthVal,
            location: location.isNotEmpty
                ? location
                : (_locationDecided ? '' : null),
            lat: _capturedLat,
            lng: _capturedLng,
            caption: caption.isEmpty ? null : caption,
            status: CatchBoxStatus.queued,
            attempts: 0,
            nextAttemptAt: null,
            rejectReason: null,
          ));
    } catch (e) {
      debugPrint('[PersonalCatch] 보관함 저장 실패: $e');
      if (!mounted) return;
      setState(() => _submitting = false);
      AppSnackBar.error(context, '보관함에 저장하지 못했어요. 다시 시도해 주세요.');
      return;
    }
    if (!mounted) return;
    unawaited(kickCatchBoxUpload(ref, userId: _item.userId));
    AppSnackBar.success(context, '보관함에 넣었어요. 인터넷이 되면 자동으로 올라가요');
    Navigator.pop(context, true);
  }

  /// 장소 칸 오른쪽. 현재 위치 버튼은 좌표가 없을 때만 — 찍을 때 잡은
  /// 좌표가 있으면 그 자리를 쓴다. 지금 위치는 찍은 곳이 아닐 수 있고,
  /// 눌러서 좌표만 바뀌면 칸의 주소와 어긋난다(지금까지와 같은 조건).
  Widget? _locationSuffix() {
    if (!_fetchingLocation && _capturedLat != null) return null;
    return CatchLocateButton(
      fetching: _fetchingLocation,
      onTap: _captureCurrentLocation,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppAppBar(
        leadingIcon: LucideIcons.x,
        leadingSemanticLabel: '닫기',
        titleWidget: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '조과 등록',
              style: AppTextStyles.h3.copyWith(color: AppColors.textPrimary),
            ),
            Text(
              _item.target.label,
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
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.xxxl,
              ),
              children: [
                CatchInputPhoto(item: _item, controller: _lengthCtrl),
                const SizedBox(height: AppSpacing.xxl),
                const CatchInputLabel('길이'),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: _lengthCtrl,
                  size: AppTextFieldSize.xl,
                  hint: '0.0',
                  unit: 'cm',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: measureInputFormatters(),
                ),
                const SizedBox(height: AppSpacing.md),
                const CatchLunkerHint(),
                const SizedBox(height: AppSpacing.xxxl),
                const CatchInputLabel('장소', note: '선택'),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _locationCtrl,
                  hint: '예) 대호만',
                  prefixIcon: const Icon(
                    LucideIcons.mapPin,
                    size: AppIconSize.md,
                    color: AppColors.textSecondary,
                  ),
                  suffixIcon: _locationSuffix(),
                ),
                const SizedBox(height: AppSpacing.xxl),
                const CatchInputLabel('메모', note: '선택'),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _captionCtrl,
                  hint: '쓴 루어, 물때 같은 걸 적어 두세요',
                  maxLines: 3,
                ),
              ],
            ),
          ),
          CatchInputSubmitBar(
            label: '등록하기',
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}
