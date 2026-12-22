import 'dart:io';
import '../../../../core/theme/app_radius.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geocoding/geocoding.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/address_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/catch_limit_options.dart';
import '../../data/league_model.dart';
import '../../data/league_repository.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/utils/banned_error_handler.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/utils/load_error_text.dart';

/// 끝난 대회의 설정을 잠그는가.
///
/// 규칙(rule)과 마리수 제한(catch_limit)은 **읽는 시점에** 순위를 만든다 —
/// `league_user_score(리그, 사람, rule, limit)` 가 그때그때 posts 를 집계한다
/// (posts.score 는 길이로만 정해지고 규칙과 무관하다). 그래서 끝난 대회의
/// 규칙을 바꾸면 **이미 확정됐던 최종 순위가 뒤집힌다.** 시즌 최고 순위
/// (get_user_season_stats) 도 같은 함수를 쓰므로 함께 흔들린다.
///
/// **취소도 끝난 것이다** — 취소 전에 올린 조과가 남아 있으므로 종료와 같이
/// 잠근다. (전에는 completed 만 봐서 취소된 대회가 전부 수정 가능했다.)
bool leagueEditIsLocked(String? status) =>
    status == 'completed' || status == 'canceled';

/// 블라인드 스위치를 잠그는가. 시작 전(모집중·새로 만들기)에만 바꿀 수 있다.
///
/// 진행 중에 켜면 이미 본 순위를 다시 가리고, 끄면 깜짝 공개가 망가진다.
/// 서버도 막는다(trg_guard_league_blind) — 잠근 스위치는 그 오류를 미리 막는다.
bool blindSwitchLocked(String? status) =>
    status != null && status != 'recruiting';

/// 저장할 때 보낼 블라인드 값. 잠겼으면 null(보내지 않음) — 같은 값이라도
/// 보내지 않아야 수정 화면의 다른 칸 저장이 서버 잠금에 걸리지 않는다.
bool? blindFieldForSave({required String? status, required bool value}) =>
    blindSwitchLocked(status) ? null : value;

/// 잠금 안내 문구. 취소된 대회를 "종료" 라고 말하지 않는다.
String leagueEditLockNotice(String? status) {
  final what = status == 'canceled' ? '취소' : '종료';
  return '$what된 리그입니다. 간단소개와 대회소개만 수정할 수 있습니다.';
}

class LeagueCreateScreen extends ConsumerStatefulWidget {
  const LeagueCreateScreen({super.key, this.league});

  /// null이면 생성 모드, non-null이면 편집 모드
  final League? league;

  @override
  ConsumerState<LeagueCreateScreen> createState() => _LeagueCreateScreenState();
}

class _LeagueCreateScreenState extends ConsumerState<LeagueCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _maxCtrl = TextEditingController();
  final _teamCapCtrl = TextEditingController();
  /// 비공개 리그 참가 비밀번호. 비워 두면 예전처럼 초대 전용이다.
  final _joinPwCtrl = TextEditingController();
  final _teamCapFocus = FocusNode();
  final _feeCtrl = TextEditingController();
  final _shortDescCtrl = TextEditingController();
  final _introCtrl = TextEditingController();

  DateTimeRange? _dateRange;
  bool _dateRangeError = false;
  final _startTimeCtrl = TextEditingController();
  final _endTimeCtrl = TextEditingController();
  // 칸에서 손을 뗄 때 '715' 를 '07:15' 로 정리한다. 치는 동안 끼어들면
  // 커서가 튀므로 포커스가 빠질 때만 건드린다.
  final _startTimeFocus = FocusNode();
  final _endTimeFocus = FocusNode();
  String _rule = '합산 길이';
  // 기본 룰이 `합산 길이` 이므로 1마리를 기본값으로 둘 수 없다 (= 최대어).
  int _catchLimit = 3; // 0=전체, 1,3,5,10, 그 외=직접입력
  /// 수정 모드에서 **저장된** catchLimit. 생성 모드는 null.
  /// `합산 길이 + 1마리` 로 이미 저장된 리그는 칩을 계속 보여주기 위해 쓴다.
  int? _storedCatchLimit;
  bool _customLimitMode = false;
  final _customLimitCtrl = TextEditingController();
  bool _isPublic = true;
  bool _isBlind = false;
  bool _isTeamMode = false;
  String _teamAssignMode = 'host';
  int _teamCapacity = 0;

  /// 정원 초기값을 한 번만 5 로 세팅하기 위한 플래그.
  ///
  /// DB DEFAULT 는 0(무제한)이어야 한다 — 기존 리그와 일반 리그가 v1 과
  /// 동일하게 동작해야 하기 때문이다. 하지만 팀전을 켜는 사람은 정원을
  /// 원할 가능성이 높으므로 **처음 켜는 순간** 화면 값만 5 로 둔다.
  /// 껐다 다시 켜면 직전 값을 유지한다.
  bool _teamCapacityTouched = false;

  // 장소 좌표
  LatLng? _selectedLatLng;

  // 상금/상품
  String _prizeType = '기타';
  final List<_PrizeItem> _prizes = [
    _PrizeItem(rank: '1위', value: ''),
    _PrizeItem(rank: '2위', value: ''),
    _PrizeItem(rank: '3위', value: ''),
  ];
  final _etcPrizeCtrl = TextEditingController();

  // 소개 이미지 (편집 모드: 기존 URL + 새 파일)
  final List<String> _existingImageUrls = [];
  final List<XFile> _newImageFiles = [];
  final _imagePicker = ImagePicker();

  bool _submitting = false;

  // 필수 항목 스크롤 앵커
  final _nameKey = GlobalKey();
  final _dateKey = GlobalKey();
  final _locationKey = GlobalKey();
  final _maxKey = GlobalKey();

  bool get _isEditMode => widget.league != null;
  bool get _isEnded => leagueEditIsLocked(widget.league?.status);

  static const _rules = ['합산 길이', '마릿수', '최대어', '무게'];

  @override
  void initState() {
    super.initState();
    _startTimeFocus.addListener(() => _normalizeOnBlur(_startTimeFocus, _startTimeCtrl));
    _endTimeFocus.addListener(() => _normalizeOnBlur(_endTimeFocus, _endTimeCtrl));
    _teamCapFocus.addListener(_normalizeTeamCapOnBlur);
    final l = widget.league;
    if (l != null) {
      _nameCtrl.text = l.title;
      _locationCtrl.text = l.location;
      _maxCtrl.text = l.maxParticipants.toString();
      _feeCtrl.text = l.entryFee > 0 ? NumberFormat('#,###').format(l.entryFee) : '';
      _shortDescCtrl.text = l.shortDescription ?? '';
      _introCtrl.text = l.description ?? '';
      _dateRange = DateTimeRange(start: l.startTime, end: l.endTime);
      if (l.startTime.hour != 0 || l.startTime.minute != 0) {
        _startTimeCtrl.text = '${l.startTime.hour.toString().padLeft(2, '0')}:${l.startTime.minute.toString().padLeft(2, '0')}';
      }
      if (l.endTime.hour != 0 || l.endTime.minute != 0) {
        _endTimeCtrl.text = '${l.endTime.hour.toString().padLeft(2, '0')}:${l.endTime.minute.toString().padLeft(2, '0')}';
      }
      _rule = l.rule;
      _catchLimit = l.catchLimit;
      _storedCatchLimit = l.catchLimit;
      _isPublic = l.isPublic;
      _isBlind = l.isBlind;
      _isTeamMode = l.isTeamMode;
    _teamAssignMode = l.teamAssignMode;
    _teamCapacity = l.teamCapacity;
    _teamCapCtrl.text = l.teamCapacity == 0 ? '' : '${l.teamCapacity}';
    // 수정 모드는 항상 DB 값을 그대로 보여준다. 자동 5 세팅이 걸리면
    // 무제한으로 운영 중인 리그가 저장만 눌렀을 때 정원 5 로 바뀐다.
    _teamCapacityTouched = true;
      if (l.lat != null && l.lng != null) {
        _selectedLatLng = LatLng(l.lat!, l.lng!);
      }
      // prizeInfo는 기타 텍스트 필드로 표시
      _prizeType = '기타';
      _etcPrizeCtrl.text = l.prizeInfo ?? '';
      _existingImageUrls.addAll(l.introImageUrls);
    } else {
      // 생성 모드 기본값
      _prizeType = '상금';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    _maxCtrl.dispose();
    _teamCapCtrl.dispose();
    _joinPwCtrl.dispose();
    _teamCapFocus.dispose();
    _feeCtrl.dispose();
    _shortDescCtrl.dispose();
    _introCtrl.dispose();
    _etcPrizeCtrl.dispose();
    _startTimeCtrl.dispose();
    _endTimeCtrl.dispose();
    _startTimeFocus.dispose();
    _endTimeFocus.dispose();
    _customLimitCtrl.dispose();
    super.dispose();
  }

  // ── 첫 번째 미입력 필수 항목으로 스크롤 ──
  Future<void> _scrollToFirstError() async {
    GlobalKey? firstKey;
    if (_nameCtrl.text.trim().isEmpty) {
      firstKey = _nameKey;
    } else if (_dateRange == null) {
      firstKey = _dateKey;
    } else {
      final m = _maxCtrl.text.trim();
      if (m.isEmpty || int.tryParse(m) == null || (int.tryParse(m) ?? 0) < 1) {
        firstKey = _maxKey;
      }
    }
    final ctx = firstKey?.currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        alignment: 0.1,
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      );
    }
  }

  // ── 개설 / 수정 공통 제출 ──
  Future<void> _submit() async {
    final formValid = _formKey.currentState?.validate() ?? false;

    if (_dateRange == null) setState(() => _dateRangeError = true);
    if (!formValid || _dateRange == null) {
      await _scrollToFirstError();
      return;
    }

    // 최대 참가자는 validator 로 끝나지 않는다. Form 이 감싼 ListView 가 화면 밖
    // 자식을 언마운트하면 그 칸은 validate() 대상에서 빠지므로, 비어 있어도
    // formValid 가 true 로 나온다. 컨트롤러 값으로 한 번 더 막아야
    // int.parse('') 가 FormatException 으로 터지지 않는다.
    // 비공개 리그는 비밀번호로 들어온다. 비번이 없으면 개설자 말고는
    // 아무도 못 들어가는 리그가 만들어진다.
    if (!_isPublic &&
        !_keepsExistingPassword &&
        _joinPwCtrl.text.trim().length < kMinJoinPasswordLength) {
      AppSnackBar.warning(context,
          '비공개 리그는 참가 비밀번호가 필요해요. ($kMinJoinPasswordLength자 이상)');
      return;
    }

    final maxN = int.tryParse(_maxCtrl.text.trim());
    if (maxN == null || maxN < kMinLeagueParticipants) {
      AppSnackBar.warning(
          context, '최대 참가자를 $kMinLeagueParticipants명 이상 입력해주세요.');
      await _scrollToFirstError();
      return;
    }

    // 시각도 조용히 넘어가면 안 된다. 예전에는 읽을 수 없는 값이 00:00 으로
    // 저장돼, 호스트는 7시로 넣은 줄 아는데 자정으로 열리는 리그가 됐다.
    final startHm = normalizeTime(_startTimeCtrl.text);
    final endHm = normalizeTime(_endTimeCtrl.text);
    if (startHm == null || endHm == null) {
      AppSnackBar.warning(context, '시작·종료 시각을 확인해주세요. (예: 715 → 07:15)');
      await _scrollToFirstError();
      return;
    }
    // 읽은 대로 칸에 되비쳐 준다 — 저장된 값과 보이는 값이 어긋나지 않게.
    _startTimeCtrl.text = startHm;
    _endTimeCtrl.text = endHm;

    setState(() => _submitting = true);
    try {
      if (_isEditMode) {
        await ref.read(leagueRepositoryProvider).updateLeague(
          id: widget.league!.id,
          title: _nameCtrl.text.trim(),
          description: _introCtrl.text.trim().isEmpty ? null : _introCtrl.text.trim(),
          shortDescription: _shortDescCtrl.text.trim().isEmpty ? null : _shortDescCtrl.text.trim(),
          clearShortDescription: _shortDescCtrl.text.trim().isEmpty,
          location: _locationCtrl.text.trim().isEmpty ? '미정' : _locationCtrl.text.trim(),
          lat: _selectedLatLng?.latitude,
          lng: _selectedLatLng?.longitude,
          startTime: _dateRange != null ? _applyTime(_dateRange!.start, startHm) : null,
          endTime: _dateRange != null ? _applyTime(_dateRange!.end, endHm) : null,
          entryFee: int.tryParse(_feeCtrl.text.replaceAll(',', '')) ?? widget.league!.entryFee,
          maxParticipants: int.tryParse(_maxCtrl.text) ?? widget.league!.maxParticipants,
          rule: _rule,
          catchLimit: _catchLimit,
          prizeInfo: _buildPrizeInfo(),
          isPublic: _isPublic,
          isBlind: blindFieldForSave(
              status: widget.league!.status, value: _isBlind),
          // 조과는 낚스타 카메라 사진만 받는다(계획 결정 13).
          allowGallery: false,
          isTeamMode: _isTeamMode,
          teamAssignMode: _teamAssignMode,
          teamCapacity: _teamCapacity,
          newImageFiles: _newImageFiles,
          existingImageUrls: _existingImageUrls,
          hostId: widget.league!.hostId,
        );
        // 비워 두면 건드리지 않는다 — 수정 때마다 비번이 풀리면 곤란하다.
        // 지우고 싶으면 공개 리그로 바꾸거나 아래 '비밀번호 해제' 를 쓴다.
        if (_joinPwCtrl.text.trim().isNotEmpty) {
          await ref.read(leagueRepositoryProvider).setJoinPassword(
              widget.league!.id, _joinPwCtrl.text.trim());
        }
        ref.invalidate(leagueDetailProvider(widget.league!.id));
        ref.invalidate(leaguesProvider);
        if (mounted) {
                    AppSnackBar.success(context, '대회 정보가 수정되었습니다.');
          context.pop();
        }
      } else {
        final user = ref.read(currentUserProvider);
        if (user == null) {
          setState(() => _submitting = false);
                    AppSnackBar.warning(context, '로그인이 필요합니다.');
          return;
        }
        final newId = await ref.read(leagueRepositoryProvider).createLeague(
          hostId: user.id,
          title: _nameCtrl.text.trim(),
          description: _introCtrl.text.trim().isEmpty ? null : _introCtrl.text.trim(),
          shortDescription: _shortDescCtrl.text.trim().isEmpty ? null : _shortDescCtrl.text.trim(),
          location: _locationCtrl.text.trim().isEmpty ? '미정' : _locationCtrl.text.trim(),
          lat: _selectedLatLng?.latitude,
          lng: _selectedLatLng?.longitude,
          startTime: _dateRange != null ? _applyTime(_dateRange!.start, startHm) : null,
          endTime: _dateRange != null ? _applyTime(_dateRange!.end, endHm) : null,
          entryFee: int.tryParse(_feeCtrl.text.replaceAll(',', '')) ?? 0,
          maxParticipants: maxN,
          fishTypes: '배스',
          rule: _rule,
          catchLimit: _catchLimit,
          prizeInfo: _buildPrizeInfo(),
          isPublic: _isPublic,
          isBlind: _isBlind,
          // 조과는 낚스타 카메라 사진만 받는다(계획 결정 13).
          allowGallery: false,
          isTeamMode: _isTeamMode,
          teamAssignMode: _teamAssignMode,
          teamCapacity: _teamCapacity,
          introImageFiles: _newImageFiles,
        );
        // 리그는 이미 만들어졌다. 여기서 비번 설정이 실패했다고 '개설 실패'
        // 를 띄우면 사용자는 다시 눌러 같은 리그를 하나 더 만든다. 그리고
        // 비번 없는 비공개 리그가 남아 아무도 못 들어간다. 그래서 이 실패는
        // 따로 잡아, 만들어졌다는 사실과 다음에 할 일을 말해 준다.
        if (!_isPublic && _joinPwCtrl.text.trim().isNotEmpty) {
          try {
            await ref
                .read(leagueRepositoryProvider)
                .setJoinPassword(newId, _joinPwCtrl.text.trim());
          } catch (e) {
            ref.invalidate(leaguesProvider);
            if (mounted) {
              AppSnackBar.warning(context,
                  '리그는 만들어졌어요. 다만 비밀번호가 저장되지 않았으니 수정에서 다시 넣어주세요.');
              context.pop();
            }
            return;
          }
        }
        ref.invalidate(leaguesProvider);
        if (mounted) context.pop();
      }
    } catch (e) {
      if (await handleIfBanned(e)) return;
      if (mounted) {
        setState(() => _submitting = false);
                AppSnackBar.error(context, actionErrorText(e,
            failed: _isEditMode
                ? '수정하지 못했어요.'
                : '리그를 개설하지 못했어요.'));
      }
    }
  }

  // ── 룰 미리보기 텍스트 ──
  String get _rulePreview {
    if (_rule == '마릿수') return '마릿수 기준으로 순위를 결정합니다';
    if (_rule == '최대어') return '가장 큰 물고기 1마리 기준';
    final limitStr = _catchLimit == 0 ? '전체' : '$_catchLimit마리';
    switch (_rule) {
      case '합산 길이': return '상위 $limitStr 길이(cm) 합산 기준';
      case '무게': return '상위 $limitStr 무게(g) 합산 기준';
      default: return '$limitStr $_rule 기준';
    }
  }

  // ── catch_limit 칩 ──
  Widget _buildLimitChip(int limit, String label, Color accent, Color divColor, Color sub, bool isDark) {
    final sel = !_customLimitMode && _catchLimit == limit;
    return AppTappable(
      onTap: _isEnded ? null : () => setState(() { _catchLimit = limit; _customLimitMode = false; }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: sel ? context.accentColor : (context.isDark ? AppColors.surface2 : AppColors.lightBg),
          borderRadius: AppRadius.brLg,
        ),
        child: Text(
          label,
          style: AppTextStyles.bodySm.copyWith(fontWeight: sel ? FontWeight.w700 : FontWeight.w400, color: sel ? (isDark ? Colors.black : Colors.white) : sub),
        ),
      ),
    );
  }

  // ── 시상 정보 문자열 생성 ──
  String? _buildPrizeInfo() {
    if (_prizeType == '기타') {
      final t = _etcPrizeCtrl.text.trim();
      return t.isEmpty ? null : t;
    }
    final lines = _prizes
        .where((p) => p.value.trim().isNotEmpty)
        .map((p) => _prizeType == '상금'
            ? '${p.rank}: ${p.value}원'
            : '${p.rank}: ${p.value}')
        .toList();
    return lines.isEmpty ? null : lines.join('\n');
  }

  /// 칸을 떠날 때 '715' → '07:15' 로 정리하고, 다시 들어오면 '0715' 로
  /// 되돌린다. 포맷터가 숫자만 남기므로, 콜론이 박힌 채로 고치려 들면
  /// 타이핑이 한 글자씩 먹힌다.
  ///
  /// 이미 걸린 비밀번호를 그대로 두는 상황인가.
  ///
  /// 수정 화면에서 리그 이름만 고쳤는데 비번이 풀리면 곤란하다. 비워 두면
  /// 건드리지 않고, 새로 치면 그때 바꾼다.
  bool get _keepsExistingPassword =>
      _isEditMode && (widget.league?.hasJoinPassword ?? false);

  /// 팀당 정원을 한 값으로 맞춘다. +/- 버튼과 입력칸이 같은 숫자를 본다.
  void _setTeamCapacity(int v) {
    final n = v < 0 ? 0 : (v > kMaxTeamCapacity ? kMaxTeamCapacity : v);
    setState(() {
      _teamCapacity = n;
      _teamCapacityTouched = true;
    });
    final text = n == 0 ? '' : '$n';
    if (_teamCapCtrl.text != text) _teamCapCtrl.text = text;
  }

  /// 칸에서 손을 뗄 때 글자를 실제 저장될 값으로 되돌린다.
  ///
  /// 두 자리까지 칠 수 있어 99 를 넣을 수 있는데 저장되는 값은 50 이다.
  /// 화면에 99 가 남아 있으면 무엇이 저장됐는지 알 수 없다. 빈 칸은
  /// 그대로 둔다 — 힌트가 '무제한' 이라 뜻이 보인다.
  void _normalizeTeamCapOnBlur() {
    if (_teamCapFocus.hasFocus) return;
    final text = _teamCapacity == 0 ? '' : '$_teamCapacity';
    if (_teamCapCtrl.text != text) _teamCapCtrl.text = text;
  }

  /// 읽을 수 없는 값은 건드리지 않고 그대로 둔다 — 지우면 뭘 잘못 쳤는지
  /// 알 수 없다. 막는 것은 제출 시점의 검증이 맡는다.
  void _normalizeOnBlur(FocusNode node, TextEditingController ctrl) {
    if (node.hasFocus) {
      final digits = ctrl.text.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits != ctrl.text) {
        ctrl.value = TextEditingValue(
          text: digits,
          selection: TextSelection.collapsed(offset: digits.length),
        );
      }
      return;
    }
    final hm = normalizeTime(ctrl.text);
    if (hm != null && hm != ctrl.text) ctrl.text = hm;
  }

  // ── 날짜+시간 조합 ──
  //
  // timeText 는 normalizeTime 을 통과한 'HH:mm' 이다.
  DateTime _applyTime(DateTime date, String timeText) {
    final parts = timeText.split(':');
    return DateTime(date.year, date.month, date.day,
        int.parse(parts[0]), int.parse(parts[1]));
  }

  // ── 날짜 선택 ──
  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final result = await showDateRangePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      initialDateRange: _dateRange,
      locale: const Locale('ko', 'KR'),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: context.isDark
                ? ColorScheme.dark(primary: context.accentColor, onPrimary: Colors.black)
                : ColorScheme.light(primary: context.accentColor, onPrimary: Colors.white),
          ),
          child: child!,
        );
      },
    );
    if (result != null) setState(() { _dateRange = result; _dateRangeError = false; });
  }

  // ── 지도 선택 팝업 ──
  Future<void> _openMapPicker() async {
    LatLng pinned = _selectedLatLng ?? const LatLng(36.8, 127.9);
    bool loading = false;
    final mapCtrl = MapController();

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => Dialog(
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.brLg),
          child: SizedBox(
            width: double.infinity,
            height: 480,
            child: Column(
              children: [
                // 헤더
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                  child: Row(
                    children: [
                      Text('장소 선택', style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700)),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(LucideIcons.x, size: AppIconSize.lg),
                        padding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                // 지도
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.zero,
                    child: Stack(
                      children: [
                        FlutterMap(
                          mapController: mapCtrl,
                          options: MapOptions(
                            initialCenter: pinned,
                            initialZoom: 9,
                            onTap: (_, latlng) => setS(() => pinned = latlng),
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.glution.nakstar',
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: pinned,
                                  width: 40,
                                  height: 40,
                                  child: Icon(LucideIcons.mapPin, color: context.accentColor, size: 40),
                                ),
                              ],
                            ),
                          ],
                        ),
                        // 안내
                        Positioned(
                          top: 10, left: 0, right: 0,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: AppRadius.brLg,
                              ),
                              child: Text('지도를 탭하여 위치를 선택하세요',
                                  style: AppTextStyles.bodySm.copyWith(color: Colors.white)),
                            ),
                          ),
                        ),
                        // 좌표 표시
                        Positioned(
                          bottom: 10, left: 0, right: 0,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: AppRadius.brLg,
                              ),
                              child: Text(
                                '${pinned.latitude.toStringAsFixed(4)}, ${pinned.longitude.toStringAsFixed(4)}',
                                style: AppTextStyles.bodySm.copyWith(color: context.accentColor, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // 확인 버튼
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: AppButton(
                    label: '이 위치로 선택',
                    fullWidth: true,
                    loading: loading,
                    onPressed: () async {
                        setS(() => loading = true);
                        String address;
                        try {
                          final placemarks = await placemarkFromCoordinates(
                            pinned.latitude, pinned.longitude,
                          );
                          if (placemarks.isNotEmpty) {
                            final p = placemarks.first;
                            final rawParts = [p.administrativeArea, p.locality, p.subLocality, p.thoroughfare]
                                .where((s) => s != null && s.isNotEmpty)
                                .toList();
                            final parts = <String>[];
                            for (final part in rawParts) {
                              if (parts.isEmpty || parts.last != part) parts.add(part!);
                            }
                            address = parts.isNotEmpty
                                ? parts.join(' ')
                                : '${pinned.latitude.toStringAsFixed(4)}, ${pinned.longitude.toStringAsFixed(4)}';
                          } else {
                            address = '${pinned.latitude.toStringAsFixed(4)}, ${pinned.longitude.toStringAsFixed(4)}';
                          }
                        } catch (_) {
                          address = '${pinned.latitude.toStringAsFixed(4)}, ${pinned.longitude.toStringAsFixed(4)}';
                        }
                        setState(() {
                          _selectedLatLng = pinned;
                          _locationCtrl.text = dedupeAddress(address);
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int get _totalImageCount => _existingImageUrls.length + _newImageFiles.length;

  Future<void> _pickImage(ImageSource source, void Function(void Function()) setS) async {
    final file = await _imagePicker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1920,
    );
    if (file == null) return;
    setS(() => setState(() => _newImageFiles.add(file)));
  }

  Future<void> _pickMultipleImages(void Function(void Function()) setS) async {
    final files = await _imagePicker.pickMultiImage(
      imageQuality: 85,
      maxWidth: 1920,
    );
    if (files.isEmpty) return;
    setS(() => setState(() => _newImageFiles.addAll(files)));
  }

  // ── 소개 이미지 팝업 ──
  Future<void> _openImagePopup() async {
    final divColor = context.isDark ? AppColors.surface3 : AppColors.lightDivider;

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) {
          final totalCount = _existingImageUrls.length + _newImageFiles.length;
          return Dialog(
            insetPadding: const EdgeInsets.all(20),
            shape: RoundedRectangleBorder(borderRadius: AppRadius.brLg),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('이미지 추가', style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700)),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(LucideIcons.x, size: AppIconSize.lg),
                        padding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // 추가된 이미지 목록
                  if (totalCount > 0) ...[
                    SizedBox(
                      height: 90,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          // 기존 URL 이미지 (편집 모드)
                          ..._existingImageUrls.asMap().entries.map((e) => Stack(
                            children: [
                              Container(
                                width: 80, height: 80,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  borderRadius: AppRadius.brSm,
                                  border: Border.all(color: divColor),
                                  image: DecorationImage(
                                    image: CachedNetworkImageProvider(e.value),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 2, right: 10,
                                child: AppTappable(
                                  onTap: () => setS(() {
                                    setState(() => _existingImageUrls.removeAt(e.key));
                                  }),
                                  child: Container(
                                    width: 20, height: 20,
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(LucideIcons.x, size: AppIconSize.xs, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          )),
                          // 새로 선택한 파일 이미지
                          ..._newImageFiles.asMap().entries.map((e) => Stack(
                            children: [
                              Container(
                                width: 80, height: 80,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  borderRadius: AppRadius.brSm,
                                  border: Border.all(color: context.accentColor.withValues(alpha: 0.4)),
                                  image: DecorationImage(
                                    image: FileImage(File(e.value.path)),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 2, right: 10,
                                child: AppTappable(
                                  onTap: () => setS(() {
                                    setState(() => _newImageFiles.removeAt(e.key));
                                  }),
                                  child: Container(
                                    width: 20, height: 20,
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(LucideIcons.x, size: AppIconSize.xs, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          )),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  // 이미지 추가 버튼들
                  Row(
                    children: [
                      Expanded(
                        child: _ImgBtn(
                          icon: LucideIcons.camera,
                          label: '카메라',
                          accent: context.accentColor,
                          isDark: context.isDark,
                          onTap: () => _pickImage(ImageSource.camera, setS),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ImgBtn(
                          icon: LucideIcons.folderOpen,
                          label: '갤러리 (복수)',
                          accent: context.accentColor,
                          isDark: context.isDark,
                          onTap: () => _pickMultipleImages(setS),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    fullWidth: true,
                    label: '완료 ($totalCount장)',
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final divColor = context.isDark ? AppColors.surface3 : AppColors.lightDivider;
    final dateText = _dateRange == null
        ? null
        : '${_dateRange!.start.year}.${_dateRange!.start.month.toString().padLeft(2, '0')}.${_dateRange!.start.day.toString().padLeft(2, '0')}  ~  ${_dateRange!.end.year}.${_dateRange!.end.month.toString().padLeft(2, '0')}.${_dateRange!.end.day.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppAppBar(
        title: _isEditMode ? '리그 수정' : '리그 개설',
        actions: [
          AppButton(
            label: _isEditMode ? '저장' : '개설',
            size: AppButtonSize.sm,
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 60),
          children: [

            // ── 종료 리그 안내 배너 ──
            if (_isEnded)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  borderRadius: AppRadius.brSm,
                ),
                child: Row(children: [
                  const Icon(LucideIcons.lock, size: AppIconSize.sm, color: AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      leagueEditLockNotice(widget.league?.status),
                      style: AppTextStyles.bodySm.copyWith(color: AppColors.warning),
                    ),
                  ),
                ]),
              ),

            // ── 대회명 ──
            Padding(
              key: _nameKey,
              padding: const EdgeInsets.only(bottom: 20),
              child: TextFormField(
                controller: _nameCtrl,
                readOnly: _isEnded,
                decoration: InputDecoration(
                  labelText: '대회명',
                  labelStyle: TextStyle(color: context.accentColor, fontWeight: FontWeight.w600),
                  hintText: '예) 2026 충주호 배스 오픈',
                  hintStyle: AppTextStyles.body.copyWith(color: sub),
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  border: OutlineInputBorder(
                    borderRadius: AppRadius.brMd,
                    borderSide: BorderSide(color: divColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: AppRadius.brMd,
                    borderSide: BorderSide(color: context.accentColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: AppRadius.brMd,
                    borderSide: BorderSide(color: context.accentColor, width: 2),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: AppRadius.brMd,
                    borderSide: BorderSide(color: AppColors.danger),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: AppRadius.brMd,
                    borderSide: BorderSide(color: AppColors.danger, width: 2),
                  ),
                  filled: true,
                  fillColor: context.isDark ? AppColors.bg : AppColors.lightSurface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                validator: (v) => v?.isEmpty == true ? '대회명을 입력해주세요' : null,
              ),
            ),

            // ── 일정 ──
            Column(
              key: _dateKey,
              mainAxisSize: MainAxisSize.min,
              children: [
            _Section(
              title: '일정',
              accent: context.accentColor,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                AppTappable(
                  onTap: _isEnded ? null : _pickDateRange,
                  child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    // 오류는 배경 틴트 한 겹으로만 알린다 — 빨간 테두리 금지
                    color: _dateRangeError
                        ? AppColors.danger.withValues(alpha: 0.12)
                        : (context.isDark ? AppColors.surface1 : AppColors.lightBg),
                    borderRadius: AppRadius.brMd,
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.calendarDays,
                          color: _dateRange != null ? context.accentColor : sub, size: AppIconSize.md),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          dateText ?? '날짜 범위를 선택하세요',
                          style: AppTextStyles.body.copyWith(color: _dateRange != null
                                ? (context.isDark ? Colors.white : Colors.black)
                                : sub, fontWeight: _dateRange != null ? FontWeight.w600 : FontWeight.w400),
                        ),
                      ),
                      if (_dateRange != null)
                        AppTappable(
                          onTap: () => setState(() => _dateRange = null),
                          child: Icon(LucideIcons.x, size: AppIconSize.sm, color: sub),
                        ),
                    ],
                  ),
                ),
                ),
                if (_dateRangeError)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 4),
                    child: Text(
                      '일정을 선택해주세요',
                      style: AppTextStyles.bodySm.copyWith(color: AppColors.danger),
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _startTimeCtrl,
                        focusNode: _startTimeFocus,
                        readOnly: _isEnded,
                        keyboardType: TextInputType.number,
                        inputFormatters: [_TimeInputFormatter()],
                        maxLength: 5,
                        decoration: InputDecoration(
                          hintText: '09:00',
                          hintStyle: AppTextStyles.bodySm.copyWith(color: sub),
                          counterText: '',
                          prefixIcon: Padding(
                            padding: const EdgeInsets.only(left: 12, right: 8),
                            child: Icon(LucideIcons.clock, size: AppIconSize.sm, color: sub),
                          ),
                          prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text('~', style: AppTextStyles.body.copyWith(color: sub)),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _endTimeCtrl,
                        focusNode: _endTimeFocus,
                        readOnly: _isEnded,
                        keyboardType: TextInputType.number,
                        inputFormatters: [_TimeInputFormatter()],
                        maxLength: 5,
                        decoration: InputDecoration(
                          hintText: '18:00',
                          hintStyle: AppTextStyles.bodySm.copyWith(color: sub),
                          counterText: '',
                          prefixIcon: Padding(
                            padding: const EdgeInsets.only(left: 12, right: 8),
                            child: Icon(LucideIcons.clock, size: AppIconSize.sm, color: sub),
                          ),
                          prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                    ),
                  ],
                ),
                ],
              ),
            ),
              ],
            ),

            // ── 장소 ──
            Column(
              key: _locationKey,
              mainAxisSize: MainAxisSize.min,
              children: [
            _Section(
              title: '장소 (선택)',
              accent: context.accentColor,
              child: Column(
                children: [
                  TextFormField(
                    controller: _locationCtrl,
                    readOnly: _isEnded,
                    decoration: InputDecoration(
                      hintText: '지도에서 선택하거나 직접 입력',
                      suffixIcon: _isEnded ? null : IconButton(
                        onPressed: _openMapPicker,
                        icon: Icon(LucideIcons.map, color: context.accentColor, size: AppIconSize.lg),
                        tooltip: '지도에서 선택',
                      ),
                    ),
                    // 장소는 선택값. 비우면 저장 시 '미정'으로 처리.
                  ),
                  if (_selectedLatLng != null) ...[
                    const SizedBox(height: 10),
                    AppTappable(
                      onTap: _openMapPicker,
                      child: ClipRRect(
                        borderRadius: AppRadius.brMd,
                        child: SizedBox(
                          height: 140,
                          child: FlutterMap(
                            options: MapOptions(
                              initialCenter: _selectedLatLng!,
                              initialZoom: 12,
                              interactionOptions: const InteractionOptions(
                                flags: InteractiveFlag.none,
                              ),
                            ),
                            children: [
                              TileLayer(
                                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'com.glution.nakstar',
                              ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: _selectedLatLng!,
                                    width: 36,
                                    height: 36,
                                    child: Icon(LucideIcons.mapPin, color: context.accentColor, size: 36),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
              ],
            ),

            // ── 순위 결정 방식 ──
            _Section(
              title: '순위 결정 방식',
              accent: context.accentColor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Step 1: 기본 방식
                  Wrap(
                    spacing: 8, runSpacing: 8,
                    children: _rules.map((rule) {
                      final sel = _rule == rule;
                      return AppTappable(
                        onTap: _isEnded ? null : () => setState(() {
                          _rule = rule;
                          _catchLimit = catchLimitAfterRuleChange(
                              rule: rule, current: _catchLimit);
                          if (rule == '마릿수' || rule == '최대어') {
                            _customLimitMode = false;
                          }
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: sel ? context.accentColor : (context.isDark ? AppColors.surface2 : AppColors.lightBg),
                            borderRadius: AppRadius.brLg,
                          ),
                          child: Text(
                            rule,
                            style: AppTextStyles.bodySm.copyWith(fontWeight: sel ? FontWeight.w700 : FontWeight.w400, color: sel ? (context.isDark ? Colors.black : Colors.white) : sub),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  // Step 2: 마릿수 제한 (마릿수·최대어 룰 제외)
                  if (_rule != '마릿수' && _rule != '최대어') ...[
                    const SizedBox(height: 14),
                    Text('몇 마리 기준으로 점수를 계산하나요?',
                        style: AppTextStyles.bodySm.copyWith(color: sub)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8, runSpacing: 8,
                      children: [
                        // `합산 길이 + 1마리` 는 `최대어` 와 같은 규칙이라 숨긴다.
                        if (showSingleCatchChip(
                            rule: _rule, storedLimit: _storedCatchLimit))
                          _buildLimitChip(1, '1마리', context.accentColor, divColor, sub, context.isDark),
                        _buildLimitChip(3, '3마리', context.accentColor, divColor, sub, context.isDark),
                        _buildLimitChip(5, '5마리', context.accentColor, divColor, sub, context.isDark),
                        _buildLimitChip(0, '전체', context.accentColor, divColor, sub, context.isDark),
                        // 직접 입력 칩
                        AppTappable(
                          onTap: _isEnded ? null : () => setState(() {
                            _customLimitMode = true;
                            _customLimitCtrl.clear();
                          }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: _customLimitMode ? context.accentColor : (context.isDark ? AppColors.surface2 : AppColors.lightBg),
                              borderRadius: AppRadius.brLg,
                            ),
                            child: Text(
                              _customLimitMode ? '${_catchLimit}마리' : '직접 입력',
                              style: AppTextStyles.bodySm.copyWith(fontWeight: _customLimitMode ? FontWeight.w700 : FontWeight.w400, color: _customLimitMode ? (context.isDark ? Colors.black : Colors.white) : sub),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_customLimitMode) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _customLimitCtrl,
                              autofocus: true,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                hintText:
                                    '${minCatchLimit(rule: _rule)}마리 이상 입력 (예: 7)',
                                hintStyle: AppTextStyles.bodySm.copyWith(color: sub),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                border: OutlineInputBorder(
                                  borderRadius: AppRadius.brSm,
                                  borderSide: BorderSide(color: divColor),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: AppRadius.brSm,
                                  borderSide: BorderSide(color: context.accentColor),
                                ),
                                suffixText: '마리',
                              ),
                              style: AppTextStyles.bodySm,
                              onChanged: (v) {
                                final n = int.tryParse(v);
                                // 합산 길이는 1마리를 받지 않는다 (= 최대어).
                                if (n != null && n >= minCatchLimit(rule: _rule)) {
                                  setState(() => _catchLimit = n);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    // 현재 설정 미리보기
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: context.accentColor.withValues(alpha: 0.08),
                        borderRadius: AppRadius.brSm,
                      ),
                      child: Row(children: [
                        Icon(LucideIcons.info, size: AppIconSize.sm, color: context.accentColor),
                        const SizedBox(width: 6),
                        Text(
                          _rulePreview,
                          style: AppTextStyles.bodySm.copyWith(color: context.accentColor, fontWeight: FontWeight.w600),
                        ),
                      ]),
                    ),
                  ],
                ],
              ),
            ),

            // ── 팀전 ──
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: AppCard(
                padding: EdgeInsets.zero,
                radius: 12,
                borderColor: _isTeamMode
                    ? context.accentColor.withValues(alpha: 0.4)
                    : divColor,
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      title: Row(children: [
                        const Text('팀전으로 진행',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: context.accentColor,
                            borderRadius: AppRadius.brXs,
                          ),
                          child: Text('NEW',
                              style: AppTextStyles.label.copyWith(color: context.isDark ? Colors.black : Colors.white)),
                        ),
                      ]),
                      subtitle: Text(
                        _isTeamMode
                            ? '팀원 각자의 점수를 합산해 팀 순위를 매깁니다'
                            : '지금처럼 개인전으로 진행합니다',
                        style: AppTextStyles.bodySm.copyWith(color: sub),
                      ),
                      value: _isTeamMode,
                      // ignore: deprecated_member_use
                      activeColor: context.accentColor,
                      onChanged: _isEnded
                          ? null
                          : (v) => setState(() {
                                _isTeamMode = v;
                                if (v && !_teamCapacityTouched) {
                                  _teamCapacity = 5;
                                  _teamCapCtrl.text = '5';
                                  _teamCapacityTouched = true;
                                }
                              }),
                    ),
                    if (_isTeamMode) ...[
                      const Divider(height: 1),

                      // 팀 선택 방식
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('팀 선택 방식', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 10),
                            Row(children: [
                              Expanded(
                                child: _AssignModeChip(
                                  label: '호스트가\n배정',
                                  selected: _teamAssignMode == 'host',
                                  onTap: _isEnded
                                      ? null
                                      : () => setState(
                                          () => _teamAssignMode = 'host'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _AssignModeChip(
                                  label: '참가자가\n선택',
                                  selected: _teamAssignMode == 'self',
                                  onTap: _isEnded
                                      ? null
                                      : () => setState(
                                          () => _teamAssignMode = 'self'),
                                ),
                              ),
                            ]),
                          ],
                        ),
                      ),

                      // 팀당 정원
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: Row(children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('팀당 정원', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
                                const SizedBox(height: 3),
                                Text('0이면 무제한',
                                    style: AppTextStyles.bodySm
                                        .copyWith(color: sub)),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: (_isEnded || _teamCapacity <= 0)
                                ? null
                                : () => _setTeamCapacity(_teamCapacity - 1),
                            icon: const Icon(LucideIcons.minus, size: AppIconSize.md),
                            tooltip: '정원 줄이기',
                          ),
                          // 버튼만 두면 20명을 맞추는 데 스무 번을 눌러야
                          // 한다. 직접 쳐 넣을 수 있게 입력칸으로 바꿨다.
                          SizedBox(
                            width: 92,
                            child: AppTextField(
                              controller: _teamCapCtrl,
                              focusNode: _teamCapFocus,
                              enabled: !_isEnded,
                              hint: '무제한',
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(2),
                              ],
                              onChanged: (v) => setState(() {
                                _teamCapacity = normalizeTeamCapacity(v);
                                _teamCapacityTouched = true;
                              }),
                            ),
                          ),
                          IconButton(
                            onPressed: (_isEnded ||
                                    _teamCapacity >= kMaxTeamCapacity)
                                ? null
                                : () => _setTeamCapacity(_teamCapacity + 1),
                            icon: const Icon(LucideIcons.plus, size: AppIconSize.md),
                            tooltip: '정원 늘리기',
                          ),
                        ]),
                      ),

                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(LucideIcons.info,
                              size: AppIconSize.sm, color: context.accentColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _teamAssignMode == 'self'
                                  ? '참가자가 직접 팀을 고릅니다. 호스트도 계속 배정할 수 있습니다.\n'
                                      '점수 규칙은 위에서 고른 그대로이고, 팀은 개설 후 리그 관리에서 만듭니다.'
                                  : '호스트만 팀을 바꿀 수 있습니다. 자동 셔플로 한 번에 배정할 수 있습니다.\n'
                                      '점수 규칙은 위에서 고른 그대로이고, 팀은 개설 후 리그 관리에서 만듭니다.',
                              style: AppTextStyles.bodySm
                                  .copyWith(height: 1.6, color: sub),
                            ),
                          ),
                        ]),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // ── 최대 참가자 + 참가비 ──
            Padding(
              key: _maxKey,
              padding: const EdgeInsets.only(bottom: 20),
              child: Row(
                children: [
                  Expanded(
                    child: _Section(
                      title: '최대 참가자',
                      accent: context.accentColor,
                      bottomPad: 0,
                      child: TextFormField(
                        controller: _maxCtrl,
                        readOnly: _isEnded,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(hintText: '0', suffixText: '명'),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return '참가 인원을 입력해주세요';
                          }
                          final n = int.tryParse(v);
                          // 혼자 하는 리그는 없다. 겨룰 상대가 있어야 한다.
                          if (n == null || n < kMinLeagueParticipants) {
                            return '$kMinLeagueParticipants명 이상 입력해주세요';
                          }
                          return null;
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _Section(
                      title: '참가비',
                      accent: context.accentColor,
                      bottomPad: 0,
                      child: TextFormField(
                        controller: _feeCtrl,
                        readOnly: _isEnded,
                        keyboardType: TextInputType.number,
                        inputFormatters: [_ThousandsFormatter()],
                        decoration: const InputDecoration(hintText: '0', suffixText: '원'),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── 상금/상품/기타 ──
            _Section(
              title: '시상',
              accent: context.accentColor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 타입 선택
                  Row(
                    children: ['상금', '상품', '기타'].map((t) {
                      final sel = _prizeType == t;
                      return AppTappable(
                        onTap: () => setState(() => _prizeType = t),
                        child: Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                          decoration: BoxDecoration(
                            color: sel ? context.accentColor : (context.isDark ? AppColors.surface2 : AppColors.lightBg),
                            borderRadius: AppRadius.brLg,
                          ),
                          child: Text(
                            t,
                            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: sel ? (context.isDark ? Colors.black : Colors.white) : sub),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  // 상금
                  if (_prizeType == '상금') ...[
                    ..._prizes.asMap().entries.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 36,
                            child: Text(
                              e.value.rank,
                              style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: e.key == 0
                                    ? AppColors.gold
                                    : e.key == 1
                                        ? AppColors.silver
                                        : AppColors.bronze),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              keyboardType: TextInputType.number,
                              inputFormatters: [_ThousandsFormatter()],
                              style: AppTextStyles.body,
                              decoration: const InputDecoration(
                                hintText: '0',
                                suffixText: '원',
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                isDense: true,
                              ),
                              onChanged: (v) => _prizes[e.key].value = v,
                            ),
                          ),
                          if (_prizes.length > 1) ...[
                            const SizedBox(width: 4),
                            AppTappable(
                              onTap: _isEnded ? null : () => setState(() {
                                _prizes.removeAt(e.key);
                                for (var i = 0; i < _prizes.length; i++) {
                                  _prizes[i].rank = '${i + 1}위';
                                }
                              }),
                              child: Icon(LucideIcons.minusCircle, size: AppIconSize.md, color: _isEnded ? AppColors.textSecondary : AppColors.danger),
                            ),
                          ],
                        ],
                      ),
                    )),
                    // 추가 버튼
                    TextButton.icon(
                      onPressed: _isEnded ? null : () => setState(() => _prizes.add(
                        _PrizeItem(rank: '${_prizes.length + 1}위', value: ''),
                      )),
                      icon: Icon(LucideIcons.plusCircle, size: AppIconSize.md, color: context.accentColor),
                      label: Text('순위 추가', style: AppTextStyles.bodySm.copyWith(color: context.accentColor)),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    ),
                  ],

                  // 상품
                  if (_prizeType == '상품') ...[
                    ..._prizes.asMap().entries.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 36,
                            child: Text(e.value.rank,
                                style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: e.key == 0
                                      ? AppColors.gold
                                      : e.key == 1
                                          ? AppColors.silver
                                          : e.key == 2
                                              ? AppColors.bronze
                                              : sub)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              style: AppTextStyles.body,
                              decoration: const InputDecoration(
                                hintText: '예) 낚시 릴 세트, 루어 박스',
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                isDense: true,
                              ),
                              onChanged: (v) => _prizes[e.key].value = v,
                            ),
                          ),
                          if (_prizes.length > 1) ...[
                            const SizedBox(width: 4),
                            AppTappable(
                              onTap: _isEnded ? null : () => setState(() {
                                _prizes.removeAt(e.key);
                                for (var i = 0; i < _prizes.length; i++) {
                                  _prizes[i].rank = '${i + 1}위';
                                }
                              }),
                              child: Icon(LucideIcons.minusCircle, size: AppIconSize.md, color: _isEnded ? AppColors.textSecondary : AppColors.danger),
                            ),
                          ],
                        ],
                      ),
                    )),
                    TextButton.icon(
                      onPressed: _isEnded ? null : () => setState(() => _prizes.add(
                        _PrizeItem(rank: '${_prizes.length + 1}위', value: ''),
                      )),
                      icon: Icon(LucideIcons.plusCircle, size: AppIconSize.md, color: context.accentColor),
                      label: Text('순위 추가', style: AppTextStyles.bodySm.copyWith(color: context.accentColor)),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    ),
                  ],

                  // 기타
                  if (_prizeType == '기타')
                    TextField(
                      controller: _etcPrizeCtrl,
                      maxLines: 3,
                      style: AppTextStyles.body,
                      decoration: const InputDecoration(
                        hintText: '시상 내용을 자유롭게 입력하세요\n예) 참가자 전원 기념품 증정',
                        alignLabelWithHint: true,
                      ),
                    ),
                ],
              ),
            ),

            // ── 간단 소개 ──
            _Section(
              title: '간단 소개',
              accent: context.accentColor,
              child: AppTextField(
                controller: _shortDescCtrl,
                maxLength: 40,
                hint: '한 줄로 대회를 소개해주세요',
              ),
            ),

            // ── 대회 소개 ──
            _Section(
              title: '대회 소개',
              accent: context.accentColor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _introCtrl,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      hintText: '대회 규정, 유의사항, 참가 방법 등을 입력하세요',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 이미지 추가 버튼
                  AppTappable(
                    onTap: _openImagePopup,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: context.isDark ? AppColors.surface1 : AppColors.lightBg,
                        borderRadius: AppRadius.brSm,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(LucideIcons.imagePlus, size: AppIconSize.md, color: context.accentColor),
                          const SizedBox(width: 8),
                          Text(
                            _totalImageCount == 0
                                ? '소개 이미지 추가'
                                : '이미지 $_totalImageCount장 추가됨',
                            style: AppTextStyles.bodySm.copyWith(color: _totalImageCount == 0 ? sub : context.accentColor, fontWeight: _totalImageCount == 0 ? FontWeight.w400 : FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // 이미지 미리보기
                  if (_totalImageCount > 0) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 80,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          ..._existingImageUrls.map((url) => Container(
                            width: 80, height: 80,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              borderRadius: AppRadius.brSm,
                              border: Border.all(color: divColor),
                              image: DecorationImage(
                                image: CachedNetworkImageProvider(url),
                                fit: BoxFit.cover,
                              ),
                            ),
                          )),
                          ..._newImageFiles.map((f) => Container(
                            width: 80, height: 80,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              borderRadius: AppRadius.brSm,
                              border: Border.all(color: context.accentColor.withValues(alpha: 0.4)),
                              image: DecorationImage(
                                image: FileImage(File(f.path)),
                                fit: BoxFit.cover,
                              ),
                            ),
                          )),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // ── 공개 설정 + 앨범 허용 ──
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: AppCard(
                padding: EdgeInsets.zero,
                radius: 12,
                borderColor: divColor,
                child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    title: Text(
                      _isPublic ? '공개 리그' : '비공개 리그',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      _isPublic
                          ? '누구나 참가 신청 가능'
                          : '비밀번호를 아는 사람만 참가',
                      style: AppTextStyles.bodySm.copyWith(color: sub),
                    ),
                    value: _isPublic,
                    // ignore: deprecated_member_use
                    activeColor: context.accentColor,
                    onChanged: _isEnded ? null : (v) => setState(() => _isPublic = v),
                  ),
                  // 비공개 리그는 비번방이다. 비밀번호가 있어야 개설된다.
                  if (!_isPublic) ...[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: AppTextField(
                        controller: _joinPwCtrl,
                        enabled: !_isEnded,
                        label: _keepsExistingPassword
                            ? '참가 비밀번호'
                            : '참가 비밀번호 (필수)',
                        hint: _keepsExistingPassword
                            ? '설정됨 — 바꾸려면 새 비밀번호 입력'
                            : '예: 1234',
                        maxLength: 20,
                        helperText:
                            '이 비밀번호를 아는 사람은 승인 없이 바로 참가합니다.',
                      ),
                    ),
                  ],
                  // 블라인드: 끝날 때까지 순위·남의 조과를 개설자만 본다.
                  // 비밀번호 칸이 공개 스위치에 붙어 있도록 그 아래에 둔다.
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    title: Text(
                      '블라인드 리그',
                      style: AppTextStyles.body
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      blindSwitchLocked(widget.league?.status)
                          ? '대회가 시작되면 바꿀 수 없어요'
                          : '대회가 끝날 때까지 순위와 조과를 개설자만 봐요',
                      style: AppTextStyles.bodySm.copyWith(color: sub),
                    ),
                    value: _isBlind,
                    // ignore: deprecated_member_use
                    activeColor: context.accentColor,
                    onChanged: blindSwitchLocked(widget.league?.status)
                        ? null
                        : (v) => setState(() => _isBlind = v),
                  ),
                ],
                ),
              ),
            ),

            AppButton(
              fullWidth: true,
              label: _isEditMode ? '수정 완료' : '리그 개설하기',
              onPressed: _submitting ? null : _submit,
              loading: _submitting,
              size: AppButtonSize.lg,
            ),
          ],
        ),
      ),
    );
  }
}

// ── 섹션 래퍼 ──
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.accent,
    required this.child,
    this.bottomPad = 20,
  });
  final String title;
  final Color accent;
  final Widget child;
  final double bottomPad;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

// ── 이미지 추가 버튼 ──
class _ImgBtn extends StatelessWidget {
  const _ImgBtn({required this.icon, required this.label, required this.accent, required this.isDark, required this.onTap});
  final IconData icon;
  final String label;
  final Color accent;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppTappable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: AppRadius.brSm,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: AppIconSize.md, color: accent),
            const SizedBox(width: 6),
            Text(label, style: AppTextStyles.bodySm.copyWith(color: accent, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

// ── 시상 항목 모델 ──
class _PrizeItem {
  _PrizeItem({required this.rank, required this.value});
  String rank;
  String value;
}

// ── 천 단위 콤마 자동 포맷 입력 (금액용) ──
class _ThousandsFormatter extends TextInputFormatter {
  final NumberFormat _fmt = NumberFormat('#,###');
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue(text: '');
    final formatted = _fmt.format(int.parse(digits));
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

// ── HH:mm 자동 포맷 입력 ──
/// 치는 동안에는 숫자만 남긴다 (최대 4자리).
///
/// 예전에는 세 자리째에서 곧바로 `71:5` 처럼 콜론을 끼워 넣었다. 7시 15분을
/// 노리고 `715` 를 치는 사람에게 없는 시각을 보여주고, 그대로 저장하면
/// 자정이 됐다. 콜론은 칸에서 손을 뗄 때 한 번만 붙인다
/// (`normalizeTime`).
class _TimeInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 4) digits = digits.substring(0, 4);
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}

/// 팀 선택 방식 2지 선택 칩. 이 화면에서만 쓰이므로 여기 둔다.
class _AssignModeChip extends StatelessWidget {
  const _AssignModeChip({
    required this.label,
    required this.selected,
    this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accentColor;
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    return Semantics(
      button: true,
      selected: selected,
      child: AppTappable(
        onTap: onTap,
        radius: AppRadius.brSm,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.1)
                : (context.isDark ? AppColors.surface2 : AppColors.lightBg),
            borderRadius: AppRadius.brSm,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(
              height: 1.35,
              color: selected ? accent : sub,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// 최상위 함수다 — 테스트가 위젯을 띄우지 않고 규칙만 검증한다.
/// 팀 하나에 넣을 수 있는 최대 인원.
const kMaxTeamCapacity = 50;

/// 팀당 정원 입력칸의 글자를 숫자로 바꾼다.
///
/// 비면 0 = 무제한이다. 칸이 두 자리라 99 까지 칠 수 있으므로 상한을
/// 넘긴 값은 상한으로 접는다 — 50 까지만 저장되는데 화면엔 99 가 남아
/// 있으면 무엇이 저장됐는지 알 수 없다.
@visibleForTesting
int normalizeTeamCapacity(String raw) {
  final n = int.tryParse(raw.trim());
  if (n == null || n < 0) return 0;
  return n > kMaxTeamCapacity ? kMaxTeamCapacity : n;
}

@visibleForTesting
/// 사람이 친 대로 시각을 읽는다. 자릿수가 의도를 말해 준다.
///
///   `7`    → 07:00      `19`   → 19:00
///   `715`  → 07:15      `1830` → 18:30
///
/// 앞 두 자리를 무조건 '시'로 자르면 7시 15분을 노리고 `715` 를 친 사람이
/// `71:5` 를 얻는다. 71시는 없으므로 예전 코드는 이걸 통째로 버리고 자정을
/// 돌려줬다 — 경고도 없이. 앞에 0 을 붙이는 사람만 제대로 입력되던 셈이다.
///
/// 읽을 수 없으면 null 이다. 호출부가 막아야 하고, 조용히 자정으로
/// 떨어뜨리지 않는다.
String? normalizeTime(String raw) {
  final d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.isEmpty) return null;

  final int h, m;
  switch (d.length) {
    case 1:
    case 2:
      h = int.parse(d);
      m = 0;
    case 3:
      h = int.parse(d.substring(0, 1));
      m = int.parse(d.substring(1));
    case 4:
      h = int.parse(d.substring(0, 2));
      m = int.parse(d.substring(2));
    default:
      return null; // 5자리 이상은 시각이 아니다
  }
  if (h > 23 || m > 59) return null;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}
