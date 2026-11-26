import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 금지 패턴을 소스에서 직접 찾는다.
///
/// spec 1 의 수치 목표를 자동 측정한다. [scanRoots] 는 규칙 대부분이 훑는
/// 디렉터리다: 공용 위젯, 테마, 그리고 Phase 3 의 새 셸 파일
/// (`app_bottom_nav.dart`, `main_screen.dart`) 이 있는 `lib/core/presentation`.
/// Phase 3~6 에서 `lib/features/` 를 정리하면 여기에 추가한다.
const scanRoots = [
  'lib/core/widgets',
  'lib/core/theme',
  'lib/core/presentation',
];

/// 규칙 하나. [bad] / [good] 은 정규식 자체를 검증하는 자기 테스트용 예시다.
class Rule {
  const Rule(
    this.pattern,
    this.reason, {
    required this.bad,
    required this.good,
    this.allow = const {},
    this.roots = scanRoots,
  });

  final String pattern;
  final String reason;
  final String bad;
  final String good;

  /// 이 규칙에서 **영구히** 제외하는 파일 — 토큰 정의처럼 구조상 예외인 곳.
  /// 아직 못 고친 기존 코드는 여기가 아니라 [ratchet] 에 둔다.
  final Set<String> allow;

  /// 이 규칙이 스캔하는 루트. 기본은 [scanRoots]. Phase 3 규칙은 `lib/features`
  /// 가 대상이라 `lib` 전체를 본다.
  final List<String> roots;
}

/// 폐기된 색 별칭 10종 전부. app_colors.dart 의 @Deprecated 목록과 같아야 한다.
const aliasPattern =
    r'\bAppColors\.(darkBg|darkSurface|darkSurface2|darkText|darkTextSub|darkDivider|neonGreen|neonGreenDim|error|liveRed)\b';

final rules = <String, Rule>{
  // ── 테두리 — spec 3.2 ──
  'border-all': Rule(r'\bBorder\.all\s*\(', '테두리 대신 surface 단계로 구분할 것',
      bad: 'border: Border.all(width: 1)', good: 'border: null'),
  'border-side': Rule(r'\bBorderSide\s*\(', '입력 포커스 테두리는 app_theme 한 곳에만',
      bad: 'side: BorderSide(width: 1)',
      good: 'side: BorderSide.none',
      allow: {'lib/core/theme/app_theme.dart'}),
  'divider': Rule(r'\b(Divider|VerticalDivider)\s*\(',
      '간격 또는 AppListGroup hairline 을 쓸 것',
      bad: 'const Divider()', good: 'const AppListGroup()'),
  // ── 색 — spec 3.2 ──
  'color-literal': Rule(r'Color\(0x[0-9A-Fa-f]{8}\)', 'AppColors 토큰을 쓸 것',
      bad: 'const Color(0xFF123456)',
      good: 'AppColors.accent',
      allow: {'lib/core/theme/app_colors.dart'}),
  'material-color': Rule(
      r'\bColors\.(red|green|grey|gray|blue|orange|amber|yellow|purple|pink|cyan|teal|indigo)\b',
      'AppColors 토큰을 쓸 것',
      bad: 'color: Colors.red',
      good: 'color: Colors.transparent'),
  'deprecated-color-alias': Rule(
      aliasPattern, '새 토큰을 쓸 것',
      bad: 'AppColors.darkTextSub', good: 'AppColors.textSecondary'),
  // ── 타이포 — spec 4.2 ──
  'font-weight-heavy': Rule(r'FontWeight\.(w800|w900)\b', 'w700 상한',
      bad: 'fontWeight: FontWeight.w800', good: 'fontWeight: FontWeight.w700'),
  'font-size-literal': Rule(r'fontSize:\s*[0-9]', 'AppTextStyles 를 쓸 것',
      bad: 'TextStyle(fontSize: 14)',
      good: 'AppTextStyles.body',
      allow: {'lib/core/theme/app_text_styles.dart'}),
  // ── 탭 요소 — spec 5.1 ──
  'gesture-detector': Rule(r'\bGestureDetector\s*\(', 'AppTappable 을 쓸 것',
      bad: 'GestureDetector(onTap: f)',
      good: 'AppTappable(onTap: f)',
      allow: {
        'lib/core/widgets/app_tappable.dart',
        'lib/core/widgets/slide_to_confirm.dart',
      }),
  'inkwell': Rule(r'\bInkWell\s*\(', 'AppTappable 을 쓸 것',
      bad: 'InkWell(onTap: f)',
      good: 'AppTappable(onTap: f)',
      allow: {'lib/core/widgets/app_tappable.dart'}),
  'material-button': Rule(
      r'\b(ElevatedButton|OutlinedButton|TextButton|IconButton|ListTile)\s*\(',
      'AppButton/AppIconButton/AppListRow 를 쓸 것',
      bad: 'TextButton(onPressed: f)', good: 'AppButton(onPressed: f)'),
  // ── 아이콘 — spec 4.4 ──
  'material-icons': Rule(r'\bIcons\.[a-z_]', 'LucideIcons 를 쓸 것',
      bad: 'Icon(Icons.add)', good: 'Icon(LucideIcons.plus)'),
  'icon-size-literal': Rule(r'\bsize:\s*[0-9]', 'AppIconSize 를 쓸 것',
      bad: 'Icon(x, size: 22)',
      good: 'Icon(x, size: AppIconSize.md)',
      allow: {'lib/core/theme/app_icon_size.dart'}),
  // ── radius — spec 4.3 ──
  'border-radius-literal': Rule(
      r'BorderRadius\.circular\(\s*-?[0-9.]', 'AppRadius 를 쓸 것',
      // 호출자가 넘긴 변수는 허용한다.
      bad: 'BorderRadius.circular(8)',
      good: 'BorderRadius.circular(r)'),
  'radius-literal': Rule(r'(?<!Border)Radius\.circular\(\s*-?[0-9.]',
      'AppRadius 를 쓸 것',
      bad: 'Radius.circular(8)',
      good: 'Radius.circular(r)',
      allow: {'lib/core/theme/app_radius.dart'}),
  // ── Phase 3 — 셸. lib 전체를 스캔한다 (lib/features 포함). ──
  // AppAppBar / SliverAppBar / `_FeedAppBar(` 같은 이름 일부는 잡지 않고,
  // `appBar: AppBar(` · `=> AppBar(` · `return AppBar(` 는 잡는다.
  // TabBar 로컬 스타일은 app_theme_tabbar_test.dart 가 괄호 균형 스캔으로 본다.
  'raw-appbar': Rule(r'(?<![A-Za-z])(?<!App)(?<!Sliver)AppBar\(',
      'AppAppBar 를 쓴다. 타이틀 크기와 우측 여백이 화면마다 달라진다',
      bad: 'appBar: AppBar(title: const Text("리그"))',
      good: "appBar: const AppAppBar(title: '리그')",
      // AppAppBar 자신이 Material AppBar 를 감싼다 — 구조상 영구 예외.
      allow: {'lib/core/widgets/app_app_bar.dart'},
      roots: ['lib']),
};

/// 아직 규칙을 못 지키는 기존 코드의 **현재 위반 수** (파일 → 규칙 → 건수).
///
/// 래칫이다. 여기 없는 규칙은 그 파일에서 0 으로 강제된다. 건수가 **정확히**
/// 같아야 통과한다 — 늘면 새 위반이라 실패하고, 줄면 숫자를 낮추라고 실패한다
/// (여유분이 남아 회귀를 흡수하지 못하게). 0 이 되면 항목을 지운다. 파일이
/// 비면 파일 항목을 지운다. Phase 6 에서 이 맵 전체가 사라지는 게 목표다.
///
/// 이유는 파일마다 적는다 (2026-11-26).
/// `deprecated-color-alias` 는 별칭 10종 전부를 센다 (최종 리뷰에서 3종 → 10종).
/// confirm_dialog·slide_to_confirm 은 `error` 를 채움 토큰으로 바꿔 각각 줄었다.
const ratchet = <String, Map<String, int>>{
  // ── Phase 4 소유: feed_screen 분해(feed_app_bar) 때 AppAppBar 로 옮긴다 ──
  // `_FeedAppBar` 래퍼 안의 AppBar 1곳. 피드 탭·검색 구조와 얽혀 있어 Phase 3 에서
  // 옮기지 않았다. 늘면 실패한다.
  'lib/features/feed/presentation/screens/feed_screen.dart': {
    'raw-appbar': 1,
  },
  // ── Phase 6 소유: splash_screen 은 이 브랜치 이전부터 있던 기존 부채 ──
  // 커스텀 애니메이션과 전용 near-black 팔레트를 쓴다. 색을 바꾸면 첫인상이
  // 달라지므로 셸 단계에서 손대지 않고 Phase 6 에서 룩과 함께 정리한다.
  // 규칙은 줄 단위로 센다 (:196 의 리터럴 2개는 1건). 늘면 실패한다.
  'lib/core/presentation/screens/splash_screen.dart': {
    'color-literal': 4,
    'font-size-literal': 2,
  },
  // ── 폐기 예정: StatusDot / StatBlock / AppSectionHeader 로 대체됨 ──
  // lib/features 에 호출처가 남아 있어 지금은 지울 수 없다. Phase 6 에서 삭제.
  'lib/core/widgets/info_chip.dart': {
    'font-size-literal': 2,
    'icon-size-literal': 2,
    'border-radius-literal': 1,
  },
  'lib/core/widgets/stat_widgets.dart': {
    'border-all': 2,
    'deprecated-color-alias': 4,
    'font-weight-heavy': 3,
    'font-size-literal': 6,
    'icon-size-literal': 1,
    'border-radius-literal': 2,
  },
  'lib/core/widgets/section_label.dart': {
    'font-size-literal': 1,
    'border-radius-literal': 1,
  },
  // ── 재설계가 필요한 기존 위젯 ──
  // 위반이 색·폰트 치환이 아니라 구조(테두리 구분선, 틴트 버튼, 커스텀 제스처)에
  // 걸려 있어 기계적 수정이 안전하지 않다. 공용 다이얼로그/시트라 시각 결과를
  // 보며 Phase 3~6 에서 AppButton/AppListGroup 기반으로 다시 만든다.
  'lib/core/widgets/confirm_dialog.dart': {
    'border-side': 1,
    'divider': 1,
    'deprecated-color-alias': 3,
    'font-weight-heavy': 1,
    'font-size-literal': 2,
    'material-button': 2,
    'icon-size-literal': 1,
    'border-radius-literal': 3,
  },
  'lib/core/widgets/update_dialog.dart': {
    'border-side': 1,
    'divider': 1,
    'deprecated-color-alias': 5,
    'font-weight-heavy': 1,
    'font-size-literal': 5,
    'material-button': 2,
    'border-radius-literal': 5,
  },
  'lib/core/widgets/app_action_sheet.dart': {
    'divider': 2,
    'deprecated-color-alias': 2,
    'font-size-literal': 1,
    'border-radius-literal': 2,
  },
  'lib/core/widgets/app_snack_bar.dart': {
    'deprecated-color-alias': 1,
    'gesture-detector': 1,
    'material-icons': 4,
    'icon-size-literal': 1,
    'border-radius-literal': 1,
  },
  'lib/core/widgets/slide_to_confirm.dart': {
    'border-all': 1,
    'color-literal': 3,
    'deprecated-color-alias': 3,
    'font-weight-heavy': 1,
    'font-size-literal': 4,
    'material-button': 1,
    'material-icons': 5,
    'icon-size-literal': 5,
    'border-radius-literal': 1,
    'radius-literal': 1,
  },
  // 입력 위젯의 텍스트색 별칭 1건. 래칫 확장(별칭 10종 전부) 으로 새로 잡혔다.
  'lib/core/widgets/app_text_field.dart': {
    'deprecated-color-alias': 1,
  },
  // Border.all 링 + borderColor 계약 때문에 호출처가 많다. Phase 6 에서 TierAvatar 와 통합.
  'lib/core/widgets/user_avatar.dart': {
    'border-all': 1,
    'color-literal': 1,
  },
  // 티어별 그라디언트 팔레트. AppColors 티어 토큰 설계 후 재작성.
  'lib/core/widgets/tier_avatar.dart': {
    'color-literal': 15,
  },
};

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

String relPath(File f) => f.path.replaceFirst('${Directory.current.path}/', '');

/// 파일별 위반 줄을 모은다. `path:line  내용` 형태. 위반 없는 파일은 뺀다.
Map<String, List<String>> violationsByFile(
  List<String> roots,
  RegExp pattern, {
  Set<String> allow = const {},
}) {
  final out = <String, List<String>>{};
  for (final f in dartFiles(roots)) {
    final rel = relPath(f);
    if (allow.contains(rel)) continue;
    final lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      // 주석 줄은 건너뛴다 — 문서에 금지 패턴을 적을 수 있어야 한다.
      if (line.trimLeft().startsWith('//')) continue;
      if (pattern.hasMatch(line)) {
        out.putIfAbsent(rel, () => []).add('$rel:${i + 1}  ${line.trim()}');
      }
    }
  }
  return out;
}

/// lib/features 용 단순 목록.
List<String> violations(List<String> roots, RegExp pattern) =>
    violationsByFile(roots, pattern).values.expand((l) => l).toList();

void main() {
  group('가드 자체 검증', () {
    test('스캔 루트가 실제로 존재한다 — 틀리면 모든 규칙이 빈 통과가 된다', () {
      for (final r in scanRoots) {
        expect(Directory(r).existsSync(), isTrue, reason: 'scanRoots 의 $r 가 없다');
      }
    });

    test('스캔 대상 파일이 있다', () {
      expect(dartFiles(scanRoots), isNotEmpty);
    });

    test('래칫의 모든 키가 실제 파일이고 규칙 이름이 맞다', () {
      for (final e in ratchet.entries) {
        expect(File(e.key).existsSync(), isTrue,
            reason: '래칫 키 ${e.key} 파일이 없다 — 오타이거나 삭제됐다. 항목을 지울 것');
        for (final r in e.value.entries) {
          expect(rules.containsKey(r.key), isTrue,
              reason: '${e.key} 의 규칙 이름 ${r.key} 는 없다');
          expect(r.value, greaterThan(0),
              reason: '${e.key} ${r.key} 가 0 이다. 항목을 지울 것');
        }
      }
    });

    for (final e in rules.entries) {
      test('규칙 ${e.key}: 위반 예시는 걸리고 정상 예시는 안 걸린다', () {
        final re = RegExp(e.value.pattern);
        expect(re.hasMatch(e.value.bad), isTrue, reason: '위반 예시를 못 잡는다');
        expect(re.hasMatch(e.value.good), isFalse, reason: '정상 예시를 잡는다');
      });
    }

    test('deprecated-color-alias 가 app_colors.dart 의 @Deprecated 색을 빠짐없이 덮는다', () {
      final src = File('lib/core/theme/app_colors.dart').readAsStringSync();
      final names = RegExp(r"@Deprecated\([^\n]*\)\s*static const Color (\w+)\s*=")
          .allMatches(src)
          .map((m) => m.group(1)!)
          .toList();
      expect(names.length, 10, reason: '폐기 색 수가 바뀌었다. aliasPattern 도 갱신할 것');
      final re = RegExp(aliasPattern);
      for (final n in names) {
        expect(re.hasMatch('AppColors.$n'), isTrue, reason: '$n 이 패턴에 없다');
      }
    });

    test('radius 규칙은 변수 인자를 허용하고 숫자 리터럴만 잡는다', () {
      final br = RegExp(rules['border-radius-literal']!.pattern);
      expect(br.hasMatch('BorderRadius.circular(r)'), isFalse);
      expect(br.hasMatch('BorderRadius.circular(radius ?? 8)'), isFalse);
      expect(br.hasMatch('BorderRadius.circular(8)'), isTrue);
      expect(br.hasMatch('BorderRadius.circular( 12.5)'), isTrue);
      final r = RegExp(rules['radius-literal']!.pattern);
      // BorderRadius.circular 를 Radius.circular 규칙이 이중 집계하지 않는다.
      expect(r.hasMatch('BorderRadius.circular(8)'), isFalse);
      expect(r.hasMatch('Radius.circular(8)'), isTrue);
    });
  });

  group('금지 패턴 — 래칫', () {
    for (final e in rules.entries) {
      test('${e.key}: ${e.value.reason}', () {
        final found = violationsByFile(e.value.roots, RegExp(e.value.pattern),
            allow: e.value.allow);
        final problems = <String>[];
        final files = {...found.keys, ...ratchet.keys};
        for (final f in files) {
          final actual = found[f]?.length ?? 0;
          final expected = ratchet[f]?[e.key] ?? 0;
          if (actual > expected) {
            problems.add('새 위반 $f: 기록 $expected → 현재 $actual\n'
                '  ${found[f]!.join('\n  ')}');
          } else if (actual < expected) {
            problems.add('개선됨 $f: 기록 $expected → 현재 $actual. '
                'ratchet 의 숫자를 $actual 로 낮출 것 (0 이면 항목 삭제)');
          }
        }
        expect(problems, isEmpty,
            reason: '${e.value.reason}\n${problems.join('\n')}');
      });
    }

    test('app_theme 의 BorderSide 는 포커스/에러 테두리뿐이다', () {
      final src = File('lib/core/theme/app_theme.dart').readAsStringSync();
      final sides = RegExp(r'\bBorderSide\s*\(').allMatches(src).length;
      // focusedBorder / errorBorder / focusedErrorBorder × 다크·라이트 = 6
      expect(sides, lessThanOrEqualTo(6),
          reason: 'app_theme 에 테두리가 $sides 개다. 포커스·에러용만 남길 것');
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
        RegExp(aliasPattern),
      );
      // ignore: avoid_print
      print('[guard] lib/features 폐기 색 별칭(일부): ${v.length}건 (Phase 6 목표 0)');
    });
  });
}
