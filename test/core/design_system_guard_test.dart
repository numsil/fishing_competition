import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 금지 패턴을 소스에서 직접 찾는다.
///
/// spec 1 의 수치 목표를 자동 측정한다. 현재 범위는 `lib/core/` 의 위젯과
/// 테마다. Phase 3~6 에서 `lib/features/` 를 정리하면 [scanRoots] 에 추가한다.
const scanRoots = ['lib/core/widgets', 'lib/core/theme'];

/// 아직 규칙을 지키지 않는 기존 위젯. 파일 단위로 모든 규칙에서 제외한다.
///
/// 새 위반을 숨기는 구멍이 되지 않도록 항목마다 이유를 적는다. Phase 6 에서
/// 파일을 고치거나 지우면서 이 목록에서 같이 뺀다. 목록이 비면 이 맵을 지운다.
const legacyWidgets = <String, String>{
  // ── 폐기 예정 (StatusDot / StatBlock / AppSectionHeader 로 대체됨) ──
  // lib/features 에 호출처가 남아 있어 지금은 지울 수 없다. Phase 6 에서 삭제.
  'lib/core/widgets/info_chip.dart': '2026-11-26 StatusDot 로 대체, Phase 6 삭제',
  'lib/core/widgets/stat_widgets.dart': '2026-11-26 StatBlock 으로 대체, Phase 6 삭제',
  'lib/core/widgets/section_label.dart': '2026-11-26 AppSectionHeader 로 대체, Phase 6 삭제',

  // ── 재설계가 필요한 기존 위젯 ──
  // 위반이 색·폰트 치환이 아니라 구조(테두리 구분선, 틴트 버튼, 커스텀 제스처,
  // 레이아웃)에 걸려 있어 기계적 수정이 안전하지 않다. 모든 화면이 쓰는 공용
  // 다이얼로그/시트라 시각 결과를 보며 Phase 3~6 에서 AppButton/AppListGroup
  // 기반으로 다시 만든다.
  'lib/core/widgets/confirm_dialog.dart':
      '2026-11-26 TextButton·Divider·BorderSide·w800·radius 20/12 — 다이얼로그 재설계 필요',
  'lib/core/widgets/update_dialog.dart':
      '2026-11-26 TextButton·Divider·BorderSide·w800·radius 20/18/12 — 다이얼로그 재설계 필요',
  'lib/core/widgets/app_action_sheet.dart':
      '2026-11-26 Divider·radius 14·darkSurface2 — 시트 재설계 필요(AppListGroup 기반)',
  'lib/core/widgets/app_snack_bar.dart':
      '2026-11-26 GestureDetector·Material Icons·radius 12 — 스낵바 재설계 필요',
  'lib/core/widgets/slide_to_confirm.dart':
      '2026-11-26 Border.all·Material Icons·Color 리터럴·w800·TextButton — 제스처 위젯, 확인 다이얼로그 재설계와 함께',
  'lib/core/widgets/user_avatar.dart':
      '2026-11-26 Border.all 링 + Color 리터럴 — 호출처 다수(borderColor 계약), Phase 6 에서 TierAvatar 와 통합',
  'lib/core/widgets/tier_avatar.dart':
      '2026-11-26 Color 리터럴 15줄(티어별 그라디언트 팔레트) — AppColors 티어 토큰 설계 후 재작성',
};

final supersededWidgets = legacyWidgets.keys.toSet();

/// 토큰 정의 파일은 색 리터럴 규칙에서 제외한다.
const colorLiteralAllowlist = {'lib/core/theme/app_colors.dart'};

List<File> dartFiles(List<String> roots) {
  final out = <File>[];
  for (final r in roots) {
    final dir = Directory(r);
    if (!dir.existsSync()) continue;
    out.addAll(dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart')));
  }
  return out;
}

/// 파일별 위반 줄을 모은다. `path:line  내용` 형태.
List<String> violations(
  List<String> roots,
  RegExp pattern, {
  Set<String> allowlist = const {},
}) {
  final out = <String>[];
  for (final f in dartFiles(roots)) {
    final rel = f.path.replaceFirst('${Directory.current.path}/', '');
    if (allowlist.contains(rel)) continue;

    final lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      // 주석 줄은 건너뛴다 — 문서에 금지 패턴을 적을 수 있어야 한다.
      if (line.trimLeft().startsWith('//')) continue;
      if (pattern.hasMatch(line)) {
        out.add('$rel:${i + 1}  ${line.trim()}');
      }
    }
  }
  return out;
}

void main() {
  group('테두리 금지 — spec 3.2', () {
    test('Border.all 을 쓰지 않는다', () {
      final v = violations(scanRoots, RegExp(r'\bBorder\.all\s*\('),
          allowlist: supersededWidgets);
      expect(v, isEmpty, reason: '테두리 대신 surface 단계로 구분할 것:\n${v.join('\n')}');
    });

    test('BorderSide 를 쓰지 않는다 — 입력 포커스만 예외', () {
      final v = violations(
        scanRoots,
        RegExp(r'\bBorderSide\s*\('),
        // 입력 필드 포커스 테두리는 접근성상 필요하다. ThemeData 한 곳에만
        // 두고 위젯에서는 쓰지 않는다.
        allowlist: {'lib/core/theme/app_theme.dart', ...supersededWidgets},
      );
      expect(v, isEmpty, reason: '다음 줄을 제거할 것:\n${v.join('\n')}');
    });

    test('app_theme 의 BorderSide 는 포커스/에러 테두리뿐이다', () {
      final src = File('lib/core/theme/app_theme.dart').readAsStringSync();
      final sides = RegExp(r'\bBorderSide\s*\(').allMatches(src).length;
      // focusedBorder / errorBorder / focusedErrorBorder × 다크·라이트 = 6
      expect(sides, lessThanOrEqualTo(6),
          reason: 'app_theme 에 테두리가 $sides 개다. 포커스·에러용만 남길 것');
    });

    test('Divider 위젯을 쓰지 않는다 — 간격 또는 AppListGroup hairline 을 쓴다', () {
      final v = violations(
          scanRoots, RegExp(r'\b(Divider|VerticalDivider)\s*\('),
          allowlist: supersededWidgets);
      expect(v, isEmpty, reason: '다음 줄을 제거할 것:\n${v.join('\n')}');
    });
  });

  group('색 하드코딩 금지 — spec 3.2', () {
    test('Color(0x…) 리터럴은 app_colors.dart 에만 있다', () {
      final v = violations(
        scanRoots,
        RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)'),
        allowlist: {...colorLiteralAllowlist, ...supersededWidgets},
      );
      expect(v, isEmpty, reason: 'AppColors 토큰을 쓸 것:\n${v.join('\n')}');
    });

    test('Colors.red / green / grey 등 Material 색을 쓰지 않는다', () {
      final v = violations(
        scanRoots,
        RegExp(
            r'\bColors\.(red|green|grey|gray|blue|orange|amber|yellow|purple|pink|cyan|teal|indigo)\b'),
        allowlist: supersededWidgets,
      );
      expect(v, isEmpty, reason: 'AppColors 토큰을 쓸 것:\n${v.join('\n')}');
    });

    test('폐기된 색 별칭(darkSurface2 등)을 쓰지 않는다', () {
      final v = violations(
        scanRoots,
        RegExp(r'\bAppColors\.(darkSurface2|darkTextSub|error)\b'),
        allowlist: supersededWidgets,
      );
      expect(v, isEmpty, reason: '새 토큰을 쓸 것:\n${v.join('\n')}');
    });
  });

  group('타이포 — spec 4.2', () {
    test('FontWeight.w800 / w900 을 쓰지 않는다', () {
      final v = violations(scanRoots, RegExp(r'FontWeight\.(w800|w900)\b'),
          allowlist: supersededWidgets);
      expect(v, isEmpty, reason: 'w700 상한. 다음 줄을 고칠 것:\n${v.join('\n')}');
    });

    test('fontSize 리터럴을 쓰지 않는다 — AppTextStyles 토큰을 쓴다', () {
      final v = violations(
        scanRoots,
        RegExp(r'fontSize:\s*[0-9]'),
        allowlist: {
          'lib/core/theme/app_text_styles.dart',
          ...supersededWidgets,
        },
      );
      expect(v, isEmpty, reason: 'AppTextStyles 를 쓸 것:\n${v.join('\n')}');
    });
  });

  group('탭 요소 — spec 5.1', () {
    /// `AppTappable` 자신과 실제 제스처를 처리하는 위젯은 제외한다.
    const tapAllowlist = {
      'lib/core/widgets/app_tappable.dart',
      'lib/core/widgets/slide_to_confirm.dart',
    };

    test('GestureDetector 를 직접 쓰지 않는다', () {
      final v = violations(
        scanRoots,
        RegExp(r'\bGestureDetector\s*\('),
        allowlist: {...tapAllowlist, ...supersededWidgets},
      );
      expect(v, isEmpty, reason: 'AppTappable 을 쓸 것:\n${v.join('\n')}');
    });

    test('Material 버튼을 쓰지 않는다', () {
      final v = violations(
        scanRoots,
        RegExp(
            r'\b(ElevatedButton|OutlinedButton|TextButton|IconButton|ListTile)\s*\('),
        allowlist: supersededWidgets,
      );
      expect(v, isEmpty,
          reason: 'AppButton/AppIconButton/AppListRow 를 쓸 것:\n${v.join('\n')}');
    });

    test('InkWell 을 직접 쓰지 않는다', () {
      final v = violations(
        scanRoots,
        RegExp(r'\bInkWell\s*\('),
        allowlist: {...tapAllowlist, ...supersededWidgets},
      );
      expect(v, isEmpty, reason: 'AppTappable 을 쓸 것:\n${v.join('\n')}');
    });
  });

  group('아이콘 — spec 4.4', () {
    test('Material Icons(Icons.*) 를 쓰지 않는다', () {
      final v = violations(scanRoots, RegExp(r'\bIcons\.[a-z_]'),
          allowlist: supersededWidgets);
      expect(v, isEmpty, reason: 'LucideIcons 를 쓸 것:\n${v.join('\n')}');
    });
  });

  group('radius — spec 4.3', () {
    test('BorderRadius.circular 에 숫자 리터럴을 쓰지 않는다 — AppRadius 토큰을 쓴다', () {
      // 호출자가 넘긴 변수(`BorderRadius.circular(r)`)는 허용한다.
      final v = violations(
        scanRoots,
        RegExp(r'BorderRadius\.circular\(\s*-?[0-9.]'),
        allowlist: supersededWidgets,
      );
      expect(v, isEmpty, reason: 'AppRadius 를 쓸 것:\n${v.join('\n')}');
    });

    test('Radius.circular 에 숫자 리터럴을 쓰지 않는다', () {
      final v = violations(
        scanRoots,
        RegExp(r'(?<!Border)Radius\.circular\(\s*-?[0-9.]'),
        allowlist: supersededWidgets,
      );
      expect(v, isEmpty, reason: 'AppRadius 를 쓸 것:\n${v.join('\n')}');
    });
  });

  group('진행 상황 측정 — 실패하지 않고 수치만 보고한다', () {
    // lib/features 는 Phase 3~6 에서 정리한다. 여기서는 기준선만 출력한다.
    test('lib/features 의 직접 만든 탭 요소 수를 출력한다', () {
      final v = violations(
        ['lib/features'],
        RegExp(
            r'\b(GestureDetector|InkWell|IconButton|TextButton|OutlinedButton|ElevatedButton|ListTile)\s*\('),
      );
      // ignore: avoid_print
      print('[guard] lib/features 직접 탭 요소: ${v.length}건 (Phase 6 목표 ≤15)');
    });

    test('lib/features 의 Border.all 수를 출력한다', () {
      final v = violations(['lib/features'], RegExp(r'\bBorder\.all\s*\('));
      // ignore: avoid_print
      print('[guard] lib/features Border.all: ${v.length}건 (Phase 6 목표 0)');
    });

    test('lib/features 의 Color 리터럴 수를 출력한다', () {
      final v = violations(
          ['lib/features'], RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)'));
      // ignore: avoid_print
      print('[guard] lib/features Color 리터럴: ${v.length}건 (Phase 6 목표 0)');
    });

    test('lib/features 의 폐기 토큰 참조 수를 출력한다', () {
      final v = violations(
        ['lib/features'],
        RegExp(r'\bAppColors\.(darkSurface2|darkTextSub|error)\b'),
      );
      // ignore: avoid_print
      print('[guard] lib/features 폐기 색 별칭(일부): ${v.length}건 (Phase 6 목표 0)');
    });
  });
}
