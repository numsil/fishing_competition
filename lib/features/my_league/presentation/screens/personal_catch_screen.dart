import 'dart:async';

import '../../../../core/theme/app_radius.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/services/location_consent_service.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/measure_input.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/utils/placemark_text.dart';
import '../../../catch_box/data/catch_box_item.dart';
import '../../../catch_box/data/catch_box_providers.dart';
import '../../../catch_box/presentation/widgets/catch_box_photo.dart';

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
        if (mounted) AppSnackBar.warning(context, '위치 서비스를 켜주세요');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        if (mounted) AppSnackBar.warning(context, '위치 권한이 거부되었습니다');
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
      AppSnackBar.error(context, '보관함에 저장하지 못했어요. 다시 시도해주세요.');
      return;
    }
    if (!mounted) return;
    unawaited(kickCatchBoxUpload(ref, userId: _item.userId));
    AppSnackBar.success(context, '보관함에 넣었어요. 인터넷이 되면 자동으로 올라가요');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final divColor = context.isDark ? AppColors.surface3 : AppColors.lightDivider;

    return Scaffold(
      backgroundColor: context.isDark ? AppColors.bg : AppColors.lightBg,
      appBar: AppAppBar(
        leadingIcon: LucideIcons.x,
        leadingSemanticLabel: '닫기',
        titleWidget: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('개인 기록',
                style: AppTextStyles.h3
                    .copyWith(color: AppColors.textPrimary)),
            Text('내 조과 앨범에 저장',
                style: AppTextStyles.label
                    .copyWith(color: AppColors.textSecondary)),
          ],
        ),
        actions: [
          AppButton(
            label: '등록',
            size: AppButtonSize.sm,
            variant: AppButtonVariant.quiet,
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
        children: [
          // ── 사진 (보관함) ──────────────────────────
          Container(
            key: const Key('catch-photo'),
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: AppRadius.brLg,
              border: Border.all(color: context.accentColor, width: 2),
            ),
            child: AspectRatio(
              aspectRatio: (_item.aspectRatio ?? (4 / 3)).clamp(0.8, 1.91),
              child: ClipRRect(
                borderRadius: AppRadius.brMd,
                child: CatchBoxPhoto(item: _item),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // ── 길이 입력 ──────────────────────────
          AppSectionHeader(title: '길이 (cm)'),
          const SizedBox(height: 10),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            radius: 14,
            borderColor: divColor,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TextField(
                    controller: _lengthCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: measureInputFormatters(),
                    style: AppTextStyles.h1,
                    decoration: InputDecoration(
                      hintText: '예) 42.5',
                      hintStyle: AppTextStyles.h1.copyWith(color: divColor),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                Text('cm',
                    style: AppTextStyles.h2.copyWith(color: sub)),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ── 장소 ──────────────────────────
          Row(
            children: [
              AppSectionHeader(title: '장소 (선택)'),
              const Spacer(),
              if (_fetchingLocation)
                Row(children: [
                  SizedBox(
                    width: 12, height: 12,
                    child: CircularProgressIndicator(strokeWidth: 1.5, color: context.accentColor),
                  ),
                  const SizedBox(width: 6),
                  Text('GPS 가져오는 중…',
                      style: AppTextStyles.bodySm.copyWith(color: sub, fontWeight: FontWeight.w600)),
                ])
              else if (_capturedLat != null)
                Row(children: [
                  Icon(LucideIcons.mapPin, size: AppIconSize.xs, color: context.accentColor),
                  const SizedBox(width: 4),
                  Text(
                    '${_capturedLat!.toStringAsFixed(5)}, ${_capturedLng!.toStringAsFixed(5)}',
                    style: AppTextStyles.bodySm.copyWith(color: context.accentColor, fontWeight: FontWeight.w600),
                  ),
                ])
              else
                AppTappable(
                  onTap: _captureCurrentLocation,
                  child: Row(children: [
                    Icon(LucideIcons.locate, size: AppIconSize.xs, color: sub),
                    const SizedBox(width: 4),
                    Text('현재 위치 가져오기',
                        style: AppTextStyles.bodySm.copyWith(color: sub, fontWeight: FontWeight.w600)),
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            radius: 12,
            borderColor: divColor,
            child: TextField(
              controller: _locationCtrl,
              style: AppTextStyles.body,
              decoration: InputDecoration(
                hintText: '예) 충주호, 소양강 등',
                hintStyle: AppTextStyles.bodySm.copyWith(color: sub),
                border: InputBorder.none,
                prefixIcon: Icon(LucideIcons.mapPin, size: AppIconSize.md, color: sub),
                contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // ── 메모 ──────────────────────────
          AppSectionHeader(title: '메모 (선택)'),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            radius: 12,
            borderColor: divColor,
            child: TextField(
              controller: _captionCtrl,
              maxLines: 3,
              style: AppTextStyles.body,
              decoration: InputDecoration(
                hintText: '조과 상황, 사용한 루어 등을 자유롭게 입력하세요',
                hintStyle: AppTextStyles.bodySm.copyWith(color: sub),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(14),
              ),
            ),
          ),
          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.08),
              borderRadius: AppRadius.brSm,
            ),
            child: Row(children: [
              Icon(LucideIcons.award, size: AppIconSize.sm, color: AppColors.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text('50cm 이상이면 자동으로 런커 배지가 부여됩니다',
                    style: AppTextStyles.bodySm.copyWith(color: AppColors.gold, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ],
      ),

      // ── 하단 등록 버튼 ────────────────────────────
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: AppButton(
            fullWidth: true,
            label: '조과 기록하기',
            onPressed: _submitting ? null : _submit,
            loading: _submitting,
          ),
        ),
      ),
    );
  }
}

