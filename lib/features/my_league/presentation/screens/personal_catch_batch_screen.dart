import 'dart:async';

import '../../../../core/theme/app_radius.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/services/location_consent_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/measure_input.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/utils/placemark_text.dart';
import '../../../catch_box/data/catch_box_item.dart';
import '../../../catch_box/data/catch_box_providers.dart';
import '../../../catch_box/presentation/widgets/catch_box_photo.dart';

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
        if (mounted) AppSnackBar.warning(context, '위치 서비스를 켜주세요');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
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

  /// 이 화면 목록에서만 뺀다. 사진은 보관함에 입력 전으로 남는다.
  void _remove(_CatchEntry entry) {
    setState(() {
      _entries.remove(entry);
    });
    entry.dispose();
    if (_entries.isEmpty && mounted) Navigator.pop(context);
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
      AppSnackBar.warning(context, '길이를 입력한 사진이 없습니다');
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
      AppSnackBar.error(context, '보관함에 저장하지 못했어요. 다시 시도해주세요.');
      return;
    }
    unawaited(kickCatchBoxUpload(ref, userId: targets.first.item.userId));
    AppSnackBar.success(context, '보관함에 넣었어요. 인터넷이 되면 자동으로 올라가요');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = context.accentColor;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Scaffold(
      appBar: AppAppBar(title: '조과 ${_entries.length}건 기록'),
      body: AbsorbPointer(
        absorbing: _submitting,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text(
              '사진을 탭하면 크게 볼 수 있습니다. 길이를 입력하지 않은 사진은 보관함에 남습니다.',
              style: AppTextStyles.bodySm.copyWith(color: sub),
            ),
            const SizedBox(height: 16),
            ..._entries.map((entry) => _EntryCard(
                  entry: entry,
                  accent: accent,
                  sub: sub,
                  onChanged: () => setState(() {}),
                  onRemove: _submitting ? null : () => _remove(entry),
                )),
            const SizedBox(height: 8),
            AppSectionHeader(title: '공통 정보'),
            const SizedBox(height: 8),
            AppTextField(
              controller: _locationCtrl,
              label: '위치',
              hint: '예) 대호만',
              suffixIcon: _fetchingLocation
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      icon: Icon(LucideIcons.mapPin, size: AppIconSize.md, color: accent),
                      onPressed: _captureCurrentLocation,
                    ),
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _captionCtrl,
              label: '메모',
              hint: '모든 조과에 함께 기록됩니다',
              maxLines: 2,
            ),
            const SizedBox(height: 24),
            AppButton(
              fullWidth: true,
              label: '$_readyCount건 등록하기',
              loading: _submitting,
              onPressed: _readyCount == 0 || _submitting ? null : _submit,
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.accent,
    required this.sub,
    required this.onChanged,
    required this.onRemove,
  });

  final _CatchEntry entry;
  final Color accent;
  final Color sub;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final ready = entry.isReady;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(10),
        radius: 14,
        borderColor: ready ? accent.withValues(alpha: 0.4) : null,
        child: Row(
          children: [
            // 길이를 적기 전에 사진을 확인해야 하므로 탭하면 크게 본다.
            AppTappable(
              onTap: () => showDialog<void>(
                context: context,
                barrierColor: Colors.black,
                builder: (_) => _PhotoViewer(item: entry.item),
              ),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: AppRadius.brSm,
                    child: CatchBoxPhoto(
                      item: entry.item,
                      width: 64,
                      height: 64,
                    ),
                  ),
                  Positioned(
                    right: 3,
                    bottom: 3,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: AppRadius.brXs,
                      ),
                      child: const Icon(LucideIcons.maximize2,
                          size: AppIconSize.xs, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppTextField(
                controller: entry.lengthCtrl,
                hint: '길이 입력',
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: measureInputFormatters(),
                onChanged: (_) => onChanged(),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'cm',
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700, color: ready ? accent : sub),
            ),
            IconButton(
              onPressed: onRemove,
              icon: Icon(LucideIcons.x, size: AppIconSize.md, color: sub),
              tooltip: '목록에서 제외',
            ),
          ],
        ),
      ),
    );
  }
}

/// 등록 전 사진 확인용 전체화면 뷰어. 확대·축소와 탭으로 닫기를 지원한다.
class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.item});

  final CatchBoxItem item;

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: AppTappable(
              onTap: () => Navigator.pop(context),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Center(
                    child: CatchBoxPhoto(item: item, fit: BoxFit.contain)),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: SafeArea(
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(LucideIcons.x, color: Colors.white, size: AppIconSize.lg),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
