# HUK / 낚스타 — 디자인 시스템

> **이 문서는 UI 작업의 단일 기준 문서입니다.** 새 화면/컴포넌트를 만들기 전에 반드시 읽고, 토큰·컴포넌트가 추가되거나 변경되면 이 문서를 함께 업데이트하세요.

앱은 **다크 전용**입니다(`themeMode: ThemeMode.dark`). 라이트 모드는 Phase 7까지 보류했고 컴파일만 유지합니다. 토큰은 `lib/core/theme/`, 공용 위젯은 `lib/core/widgets/`, 시각 확인은 `lib/dev/widget_catalog_screen.dart`(프로필 화면에서 길게 눌러 진입), 자동 검증은 `test/core/design_system_guard_test.dart` 에 있습니다.

**상태 (2026-11-27).** Phase 1(토큰) · Phase 2(공용 위젯) · Phase 3(셸: 상단바·바텀네비·탭바) · Phase 6(잔여 화면 토큰 일괄 정리)이 끝났습니다. **폐기 별칭은 전부 삭제되었습니다** — 구 토큰으로 되돌아갈 길이 없습니다.

`lib/features` 실측 (Phase 6 완료 시점):

| 항목 | 전 | 후 |
|---|---|---|
| 하드코딩 색 `Color(0xFF…)` | 279 | **0** |
| `fontSize` 숫자 리터럴 | 476 | **0** |
| `FontWeight.w800/w900` | 68 | **0** |
| Material `Icons.*` | 129 | **0** |
| `Border.all(` | 73 | **22** (배경을 올릴 수 없는 자리 — §9.5) |
| raw `GestureDetector`/`InkWell` | 137 | **5** (진짜 제스처만) |
| `Divider(color:/thickness:)` | 40 | **0** (테마가 정한다) |
| 폐기 토큰 참조 | 222 | **0** |
| `TextStyle(` 직접 생성 | 504 | **26** (크기 없는 부분 덮어쓰기 — §9.5) |

`flutter analyze` info 486 → 19. 남은 작업은 Phase 4(feed 분해) · Phase 5(Material 버튼 → `AppButton`) · Phase 7(라이트 모드 존폐)입니다.

---

## 1. Color System

`lib/core/theme/app_colors.dart` — **`Color(0x…)` 리터럴은 이 파일에만 둡니다.**

### 1.1 Surface — 3단 + 배경

테두리 대신 **밝기 차이**로 영역을 나눕니다.

| 토큰 | 값 | 용도 |
|---|---|---|
| `AppColors.bg` | `#09090B` | scaffold 배경 |
| `AppColors.surface1` | `#18181D` | 카드, 리스트 그룹 |
| `AppColors.surface2` | `#222228` | 카드 안의 박스, secondary 버튼, 눌림 상태 |
| `AppColors.surface3` | `#2C2C34` | 입력 필드, 꼭 필요한 hairline |

### 1.2 Text — 4단

| 토큰 | 값 | 용도 / 제약 |
|---|---|---|
| `AppColors.textPrimary` | `#FAFAFA` | 본문, 제목. 모든 surface 위에서 AAA |
| `AppColors.textSecondary` | `#8A8A93` | 서브텍스트, 라벨. `bg`(5.81) / `surface1`(5.17) / `surface2`(4.62) 위에서 AA. **`surface3`(4.05)에서는 미달** → 입력 필드 위에서는 `textHint` |
| `AppColors.textHint` | `#9494A0` | 입력 필드 placeholder 전용. `surface3` 위에서 4.62:1. 입력 필드 밖에서는 쓰지 않는다 |
| `AppColors.textTertiary` | `#7A7A84` | 10px 마이크로 라벨 전용. **`bg` 위에서만 AA(4.68:1).** `surface1`(4.16) / `surface2`(3.72) 위에서는 미달이므로 카드 안에서는 `textSecondary` 를 쓴다. 의미 전달에 필수인 글자에 쓰지 않는다 |

### 1.3 Accent

| 토큰 | 값 | 용도 |
|---|---|---|
| `AppColors.accent` | `#00FF88` | 브랜드. 에디토리얼 화면에서는 화면당 2곳 이하 |
| `AppColors.accentDim` | `#00CC6A` | 눌림, 보조 |
| `AppColors.onAccent` | `#000000` | accent 면 위의 글자 |

### 1.4 Semantic — 빨강은 둘로 나뉜다

| 토큰 | 값 | 용도 |
|---|---|---|
| `AppColors.danger` | `#FF8A8A` | **글자·아이콘·좌측 3px 선·6px 점.** 어두운 면 위에서 읽히는 밝은 빨강 |
| `AppColors.dangerSolid` | `#C9453F` | **면 채움 전용.** 최종 확인 다이얼로그에서만 (§9.7) |
| `AppColors.onDanger` | `#FFFFFF` | `dangerSolid` 면 위의 글자 |
| `AppColors.warning` | `#E8B45A` | 경고 |
| `AppColors.success` | = `accent` | 성공은 브랜드 색으로 통합 |
| `AppColors.info` | `#6FA8C7` | 안내 |
| `AppColors.live` | `#FF6B6B` | 실시간 배지 점 |
| `AppColors.blind` | `#A86FD4` | 블라인드 리그 배지 (tierMaster 와 같은 값이지만 서로 독립) |

### 1.5 Tier 7 · Medal 3

```dart
AppColors.tierColors   // 낮은 티어부터 7개
// tierRookie · tierAngler · tierPro · tierDiamond · tierMaster · tierGrandmaster · tierLegend(=gold)
AppColors.gold / silver / bronze   // 랭킹 1·2·3위
```

티어는 낮은 쪽이 회색에 가깝고 위로 갈수록 채도가 올라갑니다. Material 무지개 색을 쓰지 않습니다.

### 1.6 폐기된 토큰 — Phase 6에서 삭제 완료

`darkBg` · `darkSurface` · `darkSurface2` · `darkText` · `darkTextSub` · `darkDivider` · `neonGreen` · `neonGreenDim` · `error` · `liveRed` 와 글씨 별칭 `heading1~4` · `bodyBold` · `bodySmall` · `caption` · `captionBold` · `captionSmall` · `badge` 는 **삭제되었습니다.** 각각 `bg` / `surface1` / `surface2` / `textPrimary` / `textSecondary` / `surface3` / `accent` / `accentDim` / `danger`(글자) 또는 `dangerSolid`(면) / `live` 와 7단 타이포 토큰을 직접 씁니다.

`deprecated_member_use_from_same_package` 린트과 가드의 `deprecated-color-alias` 규칙도 함께 제거했습니다 — 감시할 대상이 없습니다. 대신 가드가 **`app_colors.dart`/`app_text_styles.dart` 에 `@Deprecated` 가 다시 생기지 않는지** 검사합니다. 새 별칭을 놓고 싶다면 린트와 규칙을 같이 되살려야 합니다.

### 1.7 라이트 모드

`lightBg` / `lightSurface` / `lightText` / `lightTextSub` / `lightDivider` / `navy` 는 컴파일 유지용입니다. Phase 7 전까지 손대지 않습니다.

---

## 2. Typography

`lib/core/theme/app_text_styles.dart` — 폰트는 **Pretendard**(앱에 포함). 스타일은 크기·굵기만 정의하고 **색을 담지 않습니다.** 색은 `.copyWith(color:)` 로 줍니다 (새 `TextStyle` 을 만들면 `fontFamily` 를 잃는다).

| 토큰 | 크기 | weight | 용도 |
|---|---|---|---|
| `display` | 40 | w700 | 에디토리얼 핵심 숫자 (순위, 총 마리수) |
| `h1` | 28 | w700 | 화면 제목, 큰 숫자 |
| `h2` | 20 | w700 | 섹션/카드 제목, AppBar 타이틀 |
| `h3` | 17 | w600 | 리스트 섹션 헤더, 로우 제목 |
| `body` | 15 | w500 | 기본 본문, 버튼 라벨(lg/md) |
| `bodySm` | 13 | w500 | 보조 본문, 메타정보, 버튼 라벨(sm) |
| `label` | 10 | w700 | 마이크로 라벨. 자간 0 (한글 라벨이라 양의 자간은 글자를 흩는다. 영문 대문자가 필요하면 호출부에서 `copyWith(letterSpacing: 0.9)`) |

- 인접 단이 모두 2px 이상 차이난다 (40/28/20/17/15/13/10). 위계는 크기 차이로 만든다.
- **`FontWeight` 상한은 w700.** w800/w900 금지. `FontWeight` 의 숫자는 `.value` 로 읽는다 (`.index` 는 0부터 세는 순번이라 틀린다).
- **`fontSize` 숫자 리터럴 금지** (`app_text_styles.dart` 밖에서). 토큰을 쓴다.
- 기존 18종 fontSize 를 7종으로 줄였다. 14→15, 12→13 은 상향이다 — 전 화면의 메타정보가 1px 커졌다.

### 2.1 마이그레이션 매핑

| 구 토큰 | → |
|---|---|
| `heading1` | `h2` (화면 제목이면 `h1`) |
| `heading2` · `heading3` | `h3` |
| `heading4` · `bodyBold` | `body` (굵게는 `.copyWith(fontWeight: w600)`) |
| `bodySmall` · `caption` · `captionBold` | `bodySm` |
| `captionSmall` · `badge` | `label` |

---

## 3. Spacing

`lib/core/theme/app_spacing.dart`

| 토큰 | px | | 토큰 | px |
|---|---|---|---|---|
| `xxs` | 2 | | `xxl` | 20 |
| `xs` | 4 | | `xxxl` | 24 |
| `sm` | 6 | | `huge` | 32 |
| `md` | 8 | | `mega` | 40 |
| `lg` | 12 | | `section` | **32** (섹션 사이) |
| `xl` | 16 | | `block` | **48** (위험 구역 등 블록 분리) |

```dart
AppSpacing.pageHorizontal   // 화면 좌우 16
AppSpacing.pageAll          // 전체 16
AppSpacing.card             // 카드 패딩 16
AppSpacing.listRow          // 리스트 로우 가로 16 / 세로 13
AppSpacing.gapH4 / gapH8 / gapH12 / gapH16 / gapH20 / gapH24 / gapH32 / gapH48
AppSpacing.gapW4 / gapW6 / gapW8 / ...
```

간격은 `AppSpacing` 토큰을 쓰고, 토큰에 없으면 8의 배수로 합니다.

---

## 4. Radius

`lib/core/theme/app_radius.dart` — **5종.** 기존 19종을 줄였다.

| 토큰 | px | 용도 |
|---|---|---|
| `AppRadius.sm` | 10 | 작은 칩, sm 버튼(32), 인라인 박스 |
| `AppRadius.md` | 14 | md/lg 버튼(40/48), 입력 필드, 리스트 그룹 |
| `AppRadius.lg` | 18 | 카드, 큰 컨테이너 |
| `AppRadius.xl` | 28 | 바텀시트, 다이얼로그 |
| `AppRadius.pill` | 9999 | 알약, SlideToConfirm |

```dart
AppRadius.brSm / brMd / brLg / brXl / brPill   // BorderRadius
AppRadius.brTopXl                               // 바텀시트 상단만
```

**radius 는 `AppRadius` 에서만 가져온다.** `BorderRadius.circular(12)` 같은 숫자 리터럴 금지 (가드 테스트가 막는다). 호출자가 넘긴 변수(`BorderRadius.circular(r)`)는 괜찮다.
`AppRadius.xs` / `xxl` 은 폐기 별칭이라 각각 `sm`(10) / `xl`(28) 로 **해석된다** — 이름과 값이 다르니 새 코드에서 쓰지 않는다.

---

## 4.5 Icon

`lib/core/theme/app_icon_size.dart` — 기존 16종을 3종으로 줄였다.

| 토큰 | px | 용도 |
|---|---|---|
| `AppIconSize.sm` | 16 | 인라인, 리스트 로우 내부 |
| `AppIconSize.md` | 20 | 기본. 버튼 내 아이콘, `AppIconButton` |
| `AppIconSize.lg` | 24 | 바텀네비, 강조 |
| `AppIconSize.hero` | 48 | **빈 상태 전용** (`EmptyState` 내부). 화면에서 직접 호출 금지 |
| `AppIconSize.stroke` | 1.6 | Lucide 선 두께, 앱 전체 통일 |

- **아이콘 체계는 `LucideIcons` 하나.** Material `Icons.*` 는 새 코드에서 금지.
- 크기는 `AppIconSize` 에서만 가져온다. `AppIconSize.all` 은 hero 를 포함하지 않는다 (3종).
- 아이콘은 라벨이 전하지 못하는 의미를 더할 때만 붙인다. 라벨을 되풀이하는 장식 아이콘을 넣지 않는다.

---

## 5. Elevation

`lib/core/theme/app_elevation.dart` — **2종만.** 깊이는 surface 단계로 표현한다.

```dart
AppElevation.modal(color)    // 다이얼로그 / 바텀시트
AppElevation.banner(color)   // 상단 스낵바 배너
```

일반 카드·리스트에 그림자를 넣지 않는다. `sm` / `md` / `lg` 는 폐기 별칭이다.

---

## 6. Durations

`lib/core/theme/app_durations.dart`

| 토큰 | Value | 용도 |
|---|---|---|
| `AppDurations.instant` | 100ms | 즉시 반응 (탭 피드백) |
| `AppDurations.fast` | 200ms | 작은 변화 |
| `AppDurations.normal` | 300ms | 페이지 전환, 다이얼로그 |
| `AppDurations.slow` | 450ms | 강조 애니메이션 |
| `AppDurations.dialogClose` | 300ms | **async + Navigator 패턴 대기 시간** (§9.2) |
| `AppDurations.snackBar` | 1800ms | 스낵바 노출 시간 |

---

## 7. Components

모든 탭 요소는 **4개 위젯**으로 모입니다 (§9.6): `AppButton` · `AppIconButton` · `AppListRow` · `AppTappable`. 모두 `lib/core/widgets/` 에 있고 카탈로그에서 variant × size × state 를 한눈에 볼 수 있습니다.

### 7.1 AppTappable

모든 탭 피드백의 단일 소스. 여기만 고치면 앱 전체의 눌림 반응이 바뀝니다.

```dart
AppTappable(onTap: _open, child: ...)
```

- Material 리플을 쓰지 않는다. **scale 축소(0.98) + surface2 오버레이**로 눌림을 표현한다.
- 최소 히트 영역 44. 위임받은 위젯이 자기 크기를 관리하면(버튼·카드·리스트 로우) `minHitSize: 0` 으로 끈다.
- **비활성이어도 탭을 삼킨다** (`HitTestBehavior.opaque`). 의도된 동작이다 — 탭 가능한 카드 안의 비활성 컨트롤을 눌렀을 때 카드가 대신 눌리면 안 된다. 이때 제스처 인식기를 등록하지 않으므로 **시맨틱 탭 액션도 노출하지 않는다** (스크린리더에 "누를 수 있음" 으로 읽히지 않는다).

### 7.2 AppButton

```dart
AppButton(label: '저장', onPressed: _save)                        // primary, lg(48)
AppButton(label: '취소', variant: AppButtonVariant.quiet, onPressed: _cancel)
AppButton(label: '삭제', variant: AppButtonVariant.danger, onPressed: _delete)
AppButton(label: '참가하기', fullWidth: true, onPressed: _join)   // 화면당 1개
```

| variant | 모양 | 용도 |
|---|---|---|
| `primary` | accent 채움 | 주 액션. **화면당 1개** |
| `secondary` | surface2 면, 테두리 없음 | 보조 액션 |
| `quiet` | 배경 없음, 중성 글자 | 3차 액션 (취소 등) |
| `danger` | 배경 없음, 빨간 **글자만** | 파괴적 액션 |
| `dangerSolid` | `dangerSolid` 면 | **최종 확인 다이얼로그 전용** |

크기: `lg` 48 / `md` 40 / `sm` 32. 상태: `loading`(스피너, 탭 차단), `onPressed: null`(비활성), `icon`.

**주의할 점**

- **`sm`(32)은 44pt 권장 터치 영역 미만이다.** 내부적으로 `minHitSize: 0` 이라 실제 히트 영역도 32다. **주변에 여백이 있는 인라인 용도(리스트 로우 안쪽, 칩 옆)에만 쓰고, 단독 주 액션으로 쓰지 않는다.**
- **`fullWidth: false` 가 "내용 크기" 를 보장하지는 않는다.** 타이트한 폭의 부모(예: `crossAxisAlignment.stretch` 인 `Column`)가 자식을 부모 폭으로 강제하므로, 버튼이 여전히 가로를 꽉 채운다. 내용 크기로 두고 싶으면 `Align(alignment: ..., child: AppButton(...))` 으로 감싼다 (§9.8).
- `ghost` / `outline` / `destructive` variant 와 `tone` 은 폐기. 각각 `quiet` / `secondary` / `danger` 로 옮긴다.

### 7.3 AppIconButton

```dart
AppIconButton(icon: LucideIcons.bell, semanticLabel: '알림', badge: true, onTap: _open)
```

글자가 의미를 전하면 `AppButton`, 아이콘만으로 충분하면 이 위젯. `semanticLabel` 은 **필수**(글자가 없는 버튼은 스크린리더에 이름이 없다). `md`(40) 가 단독 배치 기본, `sm`(32) 은 `AppButton.sm` 과 같은 이유로 주변 여백이 있는 곳에만. `filled`, `badge` 옵션.

### 7.4 AppCard

```dart
AppCard(child: ...)                                       // plain: surface1
AppCard(variant: AppCardVariant.inset, child: ...)        // 카드 안의 박스: surface2
AppCard(variant: AppCardVariant.accentEdge, child: ...)   // 좌측 3px accent 선
AppCard(variant: AppCardVariant.dangerEdge, child: ...)   // 좌측 3px danger 선
```

**테두리를 그리지 않는다.** 강조는 틴트 배경이 아니라 좌측 3px 선 하나. `onTap` 을 주면 `AppTappable` 을 경유한다. `surface` / `tinted` / `outlined` variant 는 폐기.

### 7.5 AppListRow / AppListGroup

```dart
AppListGroup(children: [
  AppListRow(label: '알림', onTap: _notif),                       // chevron 자동
  AppListRow(label: '언어', value: '한국어', onTap: _lang),        // chevron 대신 값
  AppListRow(label: '푸시', trailing: Switch(...)),
  AppListRow(label: '로그아웃', danger: true, onTap: _logout),     // 라벨만 빨강
])
```

설정·관리 화면의 기본 단위. `ListTile` 을 대체한다. 우측 우선순위는 `trailing > value > chevron`. `danger` 는 **라벨만 빨강**이고 chevron 도 그리지 않는다(이동이 아니라 실행이므로). 결과는 `subtitle` 에 중성색으로 적는다. 그룹은 surface1 위에 행을 쌓고 행 사이를 hairline 으로 나눈다.

### 7.6 StatusDot

```dart
StatusDot(label: '진행 중', status: StatusKind.success)
```

**점만 색을 갖고 글자는 중성색.** `InfoChip` 의 "틴트 배경 + 같은 색 테두리 + 같은 색 아이콘 + 같은 색 글자" 를 대체한다. 라벨은 `Flexible` + 한 줄 ellipsis 라서 좁은 `Row` 에서도 넘치지 않는다. 상태: `neutral` / `success` / `warning` / `danger`.

### 7.7 StatBlock

```dart
Wrap(
  spacing: AppSpacing.xxxl,
  crossAxisAlignment: WrapCrossAlignment.end,
  children: const [
    StatBlock(value: '154', unit: '마리', label: '총 조과', emphasis: StatEmphasis.primary),
    StatBlock(value: '12', label: '참가 대회'),
    StatBlock(value: '3위', label: '최고 순위', emphasis: StatEmphasis.tertiary),
  ],
)
```

**스탯 하나만 렌더한다.** 폐기 위젯 `StatBox` 와 `StatNumber` 를 대체한다. emphasis 는 `primary`(40, 화면당 1개) / `secondary`(20) / `tertiary`(15). 값은 좁으면 `FittedBox` 로 축소하고(숫자는 자르지 않는다), 라벨·단위는 ellipsis.

**규칙: 비대칭으로 배치한다. 아래는 전부 금지** — API 가 하나씩만 받아도 호출부에서 4등분 대시보드를 다시 만들 수 있기 때문이다.

- `Row(children: [Expanded(child: StatBlock…), …])`
- 스탯 사이의 `Spacer`
- `MainAxisAlignment.spaceEvenly` / `spaceAround`
- `GridView` 로 스탯 나열
- 스탯 사이 세로 구분선

"아이콘 + 회색 라벨 헤더 / 4등분 / 세로 구분선 / 작은 강조 숫자" 조합이 12개 파일에 반복되던 것이 AI 대시보드 느낌의 원인이었다. 리뷰에서 위 패턴을 보면 `emphasis` 를 섞은 배치로 되돌린다.

### 7.8 AppSectionHeader

```dart
AppSectionHeader(title: '내 대회', value: '3')       // h3 제목 + 우측 보조값
AppSectionHeader(title: 'LEAGUE', micro: true)       // 10px 대문자, 에디토리얼 전용
```

`SectionLabel` 을 대체한다. `micro` 는 `textTertiary` 를 쓰므로 **`bg` 위에서만** 쓴다(§1.2). 관리·리스트 화면에는 쓰지 않는다.

**예외: `DangerZone`.** 관리 화면 맨 아래에 놓이지만 `bg` 위에 직접 렌더되므로(카드 안에 넣지 않는다) 헤더에 `micro` 를 쓴다. 카드(surface1~3) 안에서는 대비가 4.33 / 4.00 / 3.54 로 AA 미달이므로, Phase 5 이관 시 DangerZone 을 카드 안에 넣는다면 `micro` 를 쓰면 안 된다.

### 7.9 DangerZone

```dart
DangerZone(actions: [
  DangerAction(label: '대회 삭제', description: '기록과 순위가 모두 사라져요', onTap: _confirmDelete),
])
```

화면 **스크롤 맨 아래**에 둔다. 상단 간격 48 을 스스로 넣는다. 빨강은 행의 라벨 1겹뿐이고 결과는 `description` 에 중성색으로 쓴다. `onTap` 은 보통 `showDeleteConfirmSheet`(`SlideToConfirm`)를 띄운다.

### 7.10 AppAppBar

```dart
appBar: AppAppBar(title: '리그', actions: [AppIconButton(...)])
appBar: AppAppBar(titleWidget: _Header(), bottom: TabBar(...))
```

`appBar: AppBar(` 38곳을 전부 전환했다. **`feed_screen.dart` 의 `_FeedAppBar` 래퍼 안에 `AppBar` 1곳이 남아 있고, Phase 4 (feed 분해) 가 소유한다** — 가드 래칫에 선언돼 있어 늘 수 없다. 타이틀은 h2 한 줄 ellipsis, 뒤로가기는 자동(`showBack: false` 로 끈다), `bottom` 높이는 자동 반영. `centerTitle` / `elevation` / `backgroundColor` / `titleTextStyle` 은 지정하지 않는다.

| 인자 | 기본값 | 용도 |
|---|---|---|
| `leadingIcon` | `LucideIcons.chevronLeft` | 닫기 흐름(모달성 화면)에서 `LucideIcons.x` 로 바꾼다 |
| `leadingSemanticLabel` | `'뒤로'` | 스크린리더 라벨. 아이콘을 바꾸면 `'닫기'` 처럼 함께 바꾼다 |
| `leadingEnabled` | `true` | `false` 면 뒤로가기를 비활성 표시로 그린다 (진행 중이라 나갈 수 없을 때) |
| `showBack` | `true` | `false` 면 항상 숨긴다. `true` 여도 `Navigator.canPop()` 이 false 이고 `onBack` 도 없으면 그리지 않는다 |
| `onBack` | `Navigator.maybePop` | 뒤로가기 동작. **넘기면 `canPop` 이 false 인 화면(`go` 로 진입한 signup 등)에서도 leading 이 그려진다** — 그런 호출부에서 지우지 말 것 |

```dart
// 닫기 흐름 — league_catch_screen, personal_catch_screen, league_detail_screen(내부 시트)
appBar: AppAppBar(title: '조과 등록', leadingIcon: LucideIcons.x, leadingSemanticLabel: '닫기')
```

### 7.10.1 AppBottomNav

`lib/core/presentation/widgets/app_bottom_nav.dart`. 메인 셸의 하단 네비. 활성 탭은 `accent` 색과 w700, 비활성은 `textSecondary` 와 w500 — 색만으로 표시하지 않는다 (WCAG 1.4.1). 바탕은 `surface1` 단계로 배경에서 떠 보이게 하며 테두리는 쓰지 않는다.

- **인덱스 규약:** `activeIndex` / `onTabTap` 의 인덱스는 0(홈) · 1(리그) · 3(랭킹) · 4(프로필). **2 는 중앙 원형 버튼 자리라 탭이 없다.** 중앙 버튼은 `onCenterTap` 으로 따로 받는다.
- **본문 하단 계약:** 네비가 본문 위에 떠 있으므로 본문은 `AppBottomNav.reservedHeight(context)` (`navBarHeight` 60 + 하단 세이프에어리어) 만큼 하단을 비운다. 중앙 버튼은 `fabSize` 68, 세이프에어리어 위로 `fabOffsetFromBottom` 8 만큼 뜬다.
- **glow 금지:** 중앙 버튼에 네온 번짐(`BoxShadow` glow)을 쓰지 않는다. 깊이는 surface 단계로만 만든다.
- **라벨 자간:** 라벨은 한글이라 `AppTextStyles.label` 의 자간 0 을 그대로 쓴다.

### 7.11 아직 개편되지 않은 위젯

다음은 새 규칙을 따르지 않지만 호출처가 많아 Phase 3~6에서 옮깁니다. **가드 테스트가 파일 단위로 허용해 둔 목록이다** (§9.5) — 새로 쓰지 말고, 쓰더라도 이 파일들에 위반을 더 추가하지 않는다.

| 위젯 | 상태 |
|---|---|
| `ConfirmDialog` / `showConfirmDialog` | TextButton·Divider·BorderSide·w800 — 재설계 예정 |
| `showDeleteConfirmSheet` / `SlideToConfirm` | 드래그 제스처 위젯. 확인 다이얼로그와 함께 재설계 |
| `AppSnackBar` | Material Icons, GestureDetector |
| `showAppActionSheet` / `AppMenuItem` | `AppMenuItem` 은 `AppTappable` 기반으로 전환됨. 시트는 Divider 사용 |
| `UpdateDialog` | 다이얼로그 재설계 예정 |
| `UserAvatar` / `TierAvatar` | Border.all 링, Color 리터럴 |
| `ScoreCard` / `EmptyState` / `AppTextField` | 토큰으로 정리됨 (2026-11-26) |

### 7.12 폐기 위젯 — Phase 6에서 삭제 완료

`info_chip.dart`, `section_label.dart`, `stat_widgets.dart` 는 파일째 삭제했습니다. 마지막까지 남아 있던 `StatBoxTinted`(초록 틴트 + 초록 테두리 + w800 + fontSize 하드코딩)는 spec 이 금지한 균등분할 대시보드의 부품이었고, 유일한 호출부(리그 참가자 상세 3칸)를 `StatBlock` 비대칭 배치로 바꿨습니다.

| 폐기 | 대체 |
|---|---|
| `SectionLabel` | `AppSectionHeader` |
| `StatBox` / `StatNumber` | `StatBlock` (프로필 4칸은 `ProfileStatTile`) |
| `InfoChip` / `InfoChipFilled` | 쓰던 화면의 전용 헬퍼 (`_inlineChip` / `_filledChip`) |

`InfoChip` 두 종은 각각 화면 하나에서만 쓰여서 공용 위젯으로 올리지 않았습니다. 세 번째 호출처가 생기면 `core/widgets` 로 올립니다.

---

## 8. 상태(State) 표준

모든 인터랙티브 컴포넌트는 `AppTappable` 을 경유해 같은 방식으로 상태를 표현합니다.

| 상태 | 시각적 처리 |
|---|---|
| **default** | 토큰 색 그대로 |
| **pressed** | scale 0.98 + surface2 오버레이 (`AppDurations.instant`) |
| **disabled** | opacity 45% (`onPressed == null` 기준). 탭은 삼킨다 (§7.1) |
| **loading** | 본문을 스피너로 교체, 탭 차단 |
| **selected** | accent 색 |
| **error** | 글자 `danger`. 배경·테두리를 칠하지 않는다 |

---

## 9. 패턴 / 가이드라인

### 9.1 새 UI 추가 시 체크리스트

1. **이미 있는 토큰/컴포넌트인가?** (`lib/core/theme/`, `lib/core/widgets/`, 카탈로그 확인)
2. 색은 `AppColors`, 간격은 `AppSpacing`, 모서리는 `AppRadius`, 아이콘 크기는 `AppIconSize`, 글자는 `AppTextStyles` 로 표현 가능한가?
3. 같은 패턴이 **2회 이상 반복**되면 공용 컴포넌트로 추출하고 이 문서와 카탈로그에 추가. **새 통합 위젯은 만들기 전에 확인을 받는다.**
4. **tight 폭과 loose 폭 둘 다에서 테스트했는가?** (§9.8)
5. 새 위젯은 `lib/dev/widget_catalog_screen.dart` 에 추가한다.

### 9.2 async + Navigator 패턴 (필수)

다이얼로그/시트에서 async 작업 시:

```dart
final messenger = ScaffoldMessenger.of(context);   // 1. 미리 캡처
Navigator.pop(dialogCtx);                          // 2. dialog context로 닫기
await Future.delayed(AppDurations.dialogClose);    // 3. 애니메이션 대기
await doWork();                                    // 4. 작업
AppSnackBar.success(context, '완료');               // 5. 피드백
ref.invalidate(someProvider);                      // 6. 마지막에 invalidate
```

### 9.3 색 사용 금지 사항

- `Color(0xFF...)` 인라인 ❌ → `AppColors.*` 토큰
- `Colors.grey[400]` 등 Material 색 ❌ → `AppColors.textSecondary`
- `Colors.red`, `Colors.green` ❌ → `AppColors.danger`, `AppColors.success`
- 폐기 별칭(`darkSurface2`, `darkTextSub`, `error` 등) ❌ → §1.6
- `Border.all`, `BorderSide`, `Divider` ❌ → surface 단계 또는 `AppListGroup` hairline (입력 필드 포커스/에러 테두리만 `app_theme.dart` 에 예외로 둔다)
- 빨강은 §9.7 의 1겹 규칙을 따른다

### 9.4 매직 넘버 금지

```dart
// ❌
Padding(padding: EdgeInsets.all(16))
borderRadius: BorderRadius.circular(12)
TextStyle(fontSize: 14, fontWeight: FontWeight.w800)

// ✅
Padding(padding: AppSpacing.pageAll)
borderRadius: AppRadius.brMd
AppTextStyles.body.copyWith(color: AppColors.textPrimary)
```

### 9.5 금지 패턴과 가드 테스트

`test/core/design_system_guard_test.dart` 가 소스를 직접 읽어 금지 패턴을 찾고, 있으면 `flutter test` 가 실패합니다. **현재 CI(`.github/workflows/build.yml`)는 `flutter test` 를 실행하지 않으므로 로컬에서만 동작합니다.** CI 에 `flutter test` 단계를 추가하는 것을 권장합니다(후속 작업). 줄 단위 정규식이고 `//` 로 시작하는 주석 줄은 건너뜁니다.

| 규칙 | 패턴 |
|---|---|
| 테두리 | `Border.all(` · `BorderSide(` · `Divider(` · `VerticalDivider(` (`app_theme.dart` 의 `BorderSide` 는 6개까지) |
| 색 | `Color(0x…)` (`app_colors.dart` 와 `splash_screen.dart` 만 허용 — 스플래시는 브랜드 전용 near-black 팔레트를 `_SplashPalette` 로 이름 붙여 쓴다) · `Colors.red/green/grey…` |
| 타이포 | `FontWeight.w800/w900` · `fontSize: <숫자>` (`app_text_styles.dart` 만 허용) |
| 탭 요소 | `GestureDetector(` · `InkWell(` (`app_tappable`, `slide_to_confirm` 만 허용) · `ElevatedButton/OutlinedButton/TextButton/IconButton/ListTile(` |
| 아이콘 | `Icons.<소문자>` · `size: <숫자>` (`app_icon_size.dart` 만 허용) |
| radius | `BorderRadius.circular(<숫자>` · `Radius.circular(<숫자>` |
| 셸 (`raw-appbar`) | `lib` 전체에서 `AppAppBar(` / `SliverAppBar(` 가 아닌 `AppBar(` (`appBar:` 형태뿐 아니라 `=> AppBar(` · `return AppBar(` 도). `feed_screen` 1건은 래칫에 기록 (Phase 4 소유). `TabBar` 로컬 스타일은 이 가드가 아니라 `test/core/theme/app_theme_tabbar_test.dart` 의 괄호 균형 스캔이 권위 있는 검사다 |

**검사 범위는 규칙마다 `roots` 로 정한다.** 기본(`scanRoots`)은 `lib/core/widgets` · `lib/core/theme` · `lib/core/presentation` 이고, `raw-appbar` 는 `lib` 전체다. 테스트 파일은 검사하지 않는다.

**`lib/features` 는 이 가드가 아니라 `test/features/phase6/` 의 7개 테스트가 지킨다.** 가드의 `scanRoots` 에 `lib/features` 를 넣지 않은 이유: 가드의 16개 규칙 중 `material-button`(IconButton/TextButton/ListTile 74곳) · `border-radius-literal` · `icon-size-literal`(대역 밖 77곳) · `material-color` 는 Phase 6 의 범위가 아니다. 넣으면 수백 줄짜리 래칫을 선언해야 하고, 그 래칫은 "무엇이 부채인지"를 가리는 잡음이 된다. Phase 6 이 실제로 끝낸 것만 전용 테스트가 **0 또는 선언된 수**로 강제한다:

| 테스트 | 강제하는 것 |
|---|---|
| `deprecated_token_test.dart` | 폐기 색·글씨 별칭 0 |
| `color_test.dart` | 영역별 `Color(0xFF…)` 0 (래칫 비어 있음) |
| `text_style_test.dart` | `fontSize` 숫자 0 · `w800/w900` 0 · `TextStyle(` 영역별 래칫(합 26) |
| `icon_test.dart` | Material `Icons.*` 0 |
| `border_divider_test.dart` | `Border.all` 정확히 22 · `Divider` 의 `color`/`thickness` 0 |
| `tappable_test.dart` | raw 탭 요소는 `// 제스처 예외:` 주석 필수 + 그 주석이 실제 제스처 콜백과 함께만 쓰임 |
| `obsolete_widget_test.dart` | 폐기 위젯 참조 0 |
| `material_palette_test.dart` | `Colors.*`(transparent 제외) 영역별 래칫(합 386) — 늘어남 방지 |

**`Colors.*` 386곳은 아직 남아 있다.** spec 의 Global Constraint 는 `Colors.transparent` 외의 Material 색을 금지하지만 Phase 6 은 `Color(0xFF…)` 리터럴만 0 으로 만들었다. `white` 187곳과 `black` 130곳은 대부분 **사진·영상 위**의 글자·아이콘·그라데이션 오버레이라 테마 surface 위가 아니고, `textPrimary`(#FAFAFA)로 바꾸면 미디어 위에서 미묘하게 탁해진다. `grey`/`green`/`red`/`orange`/`blue` 69곳은 토큰으로 가야 한다 (Phase 7). 폐기 토큰을 감시했던 린트를 껐으므로 `material_palette_test.dart` 가 늘어남을 막는 유일한 장치다.

**남긴 22곳의 `Border.all` 과 26곳의 `TextStyle(`.** 테두리는 배경을 올릴 수 없는 자리다 — 색 원을 배경에서 떼어내는 고리 8곳(순위 메달·아바타 점·선택 번호), 사진 위의 선택/대표 표시 12곳, 팀 색 스와치 1곳, 다이얼로그 "수정됨" 1곳. `TextStyle(` 은 크기를 갖지 않는 부분 덮어쓰기다 — `Text('…', style: TextStyle(color: sub))` 처럼 크기를 테마(`bodyMedium` = `bodySm`)에서 물려받는다. 토큰으로 바꾸면 크기가 명시되면서 `ListTile`(title 은 `titleMedium`)·`TextSpan`(부모 상속)에서 상속이 끊긴다.

**`ratchet` — 파일별·규칙별 위반 수 기록.** 아직 규칙을 못 지키는 기존 위젯(`stat_widgets` · `confirm_dialog` · `update_dialog` · `app_action_sheet` · `app_snack_bar` · `slide_to_confirm` · `user_avatar` · `tier_avatar`)은 **파일 → 규칙 → 현재 건수**로 기록한다. 파일 전체를 면제하지 않으므로 기록에 없는 규칙은 그 파일에서도 0 으로 강제된다 (`tier_avatar` 에 새 `Border.all` 을 넣으면 실패). 건수는 **정확히** 같아야 통과한다 — 늘면 새 위반이라 실패하고, 줄면 "숫자를 낮추라"고 실패한다. 고칠 때마다 숫자를 내리고, 0 이 되면 항목을 지운다. Phase 6 에서 이 맵 전체가 사라지는 게 목표다. 키가 존재하지 않는 파일이거나 규칙 이름이 틀리면 그것도 실패한다.

**가드 자체의 검증.** 스캔 루트가 존재하는지, 스캔할 파일이 있는지(경로가 틀리면 모든 규칙이 빈 통과가 된다), 규칙마다 위반 예시는 걸리고 정상 예시는 안 걸리는지를 테스트가 확인한다. 토큰 정의 파일처럼 구조상 영구 예외는 각 규칙의 `allow` 에 둔다.

**진행 상황 측정.** 같은 파일의 마지막 그룹은 실패하지 않고 `lib/features` 의 현재 위반 수를 출력한다 (`flutter test test/core/design_system_guard_test.dart` 로 본다). Phase 6 완료 시점: Color 리터럴 0 · `Border.all` 22 · `TextStyle(` 26 · 직접 탭 요소 79(제스처 예외 5 + Material 버튼 74, 후자는 Phase 5 소유).

**새 규칙을 추가하려면:** `rules` 맵에 항목을 더한다 (패턴, 이유, 위반 예시 `bad`, 정상 예시 `good`). 현재 위반이 있으면 `ratchet` 에 건수를 기록한다.

### 9.6 탭 가능한 요소

`GestureDetector` / `InkWell` 을 직접 쓰지 않는다. 다음 4개 중 하나를 쓴다.

| 쓸 것 | 언제 |
|---|---|
| `AppButton` | 라벨이 있는 버튼 |
| `AppIconButton` | 아이콘만 있는 버튼 |
| `AppListRow` | 리스트 행 |
| `AppTappable` | 위 3개로 안 되는 임의 영역 |

**제스처 예외.** 실제 제스처(드래그·핀치줌·스와이프·더블탭)를 처리하는 경우만 `GestureDetector` 가 정당하다. 현재 허용된 7개 파일:

| 파일 | 제스처 |
|---|---|
| `core/widgets/slide_to_confirm.dart` | 수평 드래그 |
| `features/feed/.../fullscreen_image_viewer.dart` | 핀치줌, 드래그 닫기 |
| `features/feed/.../fullscreen_video_viewer.dart` | 드래그 닫기 |
| `features/feed/.../post_image_carousel.dart` | 스와이프, 더블탭 좋아요 |
| `features/feed/.../feed_video_player.dart` | 탭 재생/일시정지 |
| `features/dm/.../dm_list_screen.dart` | 스와이프 액션 |
| `features/notifications/.../notification_screen.dart` | 스와이프 액션 |

**전체폭 버튼은 화면당 1개.** `fullWidth` 의 기본값은 `false`. 보조 액션은 `md`(40) 인라인, 3차는 `quiet`. 가장 아래에 전체폭 버튼 두 개를 나란히 쌓지 않는다.

### 9.7 빨강 사용

한 요소에 빨강은 **한 겹만** 쓴다. (이 규칙이 필요했던 이유: 거부된 인증 배너는 빨간 배경 + 빨간 테두리 + 빨간 아이콘 + 빨간 글씨의 4겹이었고, 리그 관리 화면 하나에 빨간 요소가 7개였다. 전부 같은 무게로 보여 아무것도 경고처럼 읽히지 않았다.)

- **허용 형태:** 글자만 / 좌측 3px 선만(`AppCardVariant.dangerEdge`) / 6px 점만(`StatusDot`)
- **금지 형태:** 틴트 배경 + 테두리 조합 · 배경과 글자 동시 · 아이콘과 글자 동시
- **상태 표시**는 `StatusDot` (점만 색, 글자는 중성)
- **위험 액션**은 `DangerZone` 에 모으고 `SlideToConfirm` 으로 실행한다. 본문 중간에 빨간 버튼을 두지 않는다.
- **`dangerSolid`(면 채움)** 은 최종 확인 다이얼로그에서만.
- 글자·아이콘·선·점은 `danger`, 면은 `dangerSolid` — 둘을 바꿔 쓰지 않는다.

### 9.8 제약(constraint) 처리 — 반드시 읽을 것

**Task 6~12 에서 제약 버그 7건이 나왔다.** 전부 같은 계열이다: **부모가 주는 제약이 타이트(tight)인지 느슨(loose)인지에 따라 같은 위젯이 다른 크기가 된다.** 한쪽에서만 테스트하면 다른 쪽에서 터진다. 아래는 실제로 걸린 패턴과 통한 해결책이다.

| # | 증상 | 원인 | 해결 |
|---|---|---|---|
| 1 | `Stack` 안의 자식이 부모 크기까지 안 늘어나거나, 반대로 예상 밖으로 커진다 | `Stack` 기본값이 `StackFit.loose` — 자식이 타이트 제약을 받지 못한다 | `Stack(fit: StackFit.passthrough, ...)` 로 부모 제약을 그대로 전달 |
| 2 | 느슨한 폭에서 `Row` 가 가로를 전부 차지한다 | `Row` 안 `Expanded` 가 남는 폭을 전부 채운다 | `mainAxisSize: MainAxisSize.min` + `mainAxisAlignment: spaceBetween` + 텍스트에 `Flexible`. 타이트면 `spaceBetween` 이 양끝으로 밀고, 느슨하면 내용 크기로 줄어든다 |
| 3 | 테스트에서는 통과했는데 실제 화면에서 레이아웃이 다르다 | 하니스에 `SizedBox(width: 200, child: w)` 를 썼다 — `SizedBox` 는 자식에게 **타이트** 제약을 준다. "느슨한 폭" 을 시험하려던 것이 타이트 시험이 됐다 | 느슨한 하니스는 `Align(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: 200), child: w))`. 타이트는 `SizedBox(width:)` |
| 4 | 크기를 고정한 자식(`SizedBox(width: 24)` 등)이 타이트 부모 안에서 부모 크기로 늘어난다 | 타이트 제약은 자식의 자기 크기 요청을 무시하고 덮어쓴다 | `Align(widthFactor: 1, heightFactor: 1, child: ...)` 로 감싸 제약을 느슨하게 풀고 내용 크기로 둔다 |
| 5 | `Column(crossAxisAlignment: start)` 가 타이트 폭에서는 내용 폭으로 줄어든다 | `start` 는 자식에게 느슨한 폭을 준다 — 부모가 타이트여도 자식은 자기 크기로 | 가로를 채워야 하면 `crossAxisAlignment: stretch` |
| 6 | 그런데 `stretch` 로 바꾸면 느슨한 폭(Center 등)에서 화면 전체로 퍼진다 | `stretch` 는 가능한 최대 폭을 요구한다 | `IntrinsicWidth` + `stretch` — 가장 넓은 자식에 폭을 맞춘 뒤 그 폭으로 정렬. 비용이 있으니 작은 서브트리에만 (5·6 은 `start` 와 `stretch` 가 서로 반대 방향으로 틀리는 한 쌍이다) |
| 7 | `AppButton(fullWidth: false)` 가 스트레치 `Column` 에서 가로를 꽉 채운다 | 타이트 폭 부모가 자식을 강제한다 (#4 와 같은 뿌리) | 호출부에서 `Align(alignment: Alignment.centerLeft, child: AppButton(...))` |

**원칙**

1. 위젯은 자기가 타이트 제약을 받을지 느슨한 제약을 받을지 모른다. **둘 다 받아도 의도한 대로 동작하게 만든다.**
2. 폭을 채울지 내용에 맞출지는 위젯 문서에 한 줄로 적는다 ("타이트면 전체 폭, 느슨하면 내용 크기").
3. 고정 크기와 `Expanded` 를 섞을 때는 어느 쪽 제약에서 터질지 먼저 그려 본다.

**테스트 규칙 — 새 공용 위젯은 tight 와 loose 폭을 모두 테스트해야 한다.**

```dart
// tight: 부모가 폭을 강제한다 (스트레치 Column, ListView, 고정 폭 슬롯)
Widget tight(Widget w) => MaterialApp(home: Scaffold(
    body: Center(child: SizedBox(width: 200, child: w))));

// loose: 부모가 상한만 준다 (Center, Align, Wrap, Row 안 Flexible)
Widget loose(Widget w) => MaterialApp(home: Scaffold(
    body: Align(alignment: Alignment.topLeft,
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200), child: w))));
```

두 하니스에서 각각 (1) 예외 없음 (`tester.takeException()` 이 null), (2) 실제 크기(`tester.getSize` / `getRect`)가 문서에 적은 대로, (3) 아주 좁은 폭(≈120)에서도 넘치지 않음을 확인한다. 카탈로그를 320px 폭에서 끝까지 스크롤해 오버플로가 없는지 보는 것도 유효한 스모크 테스트다 — 이번에 `ScoreCard` 오버플로가 이렇게 잡혔다.

---

## 10. 폴더 구조

```
lib/core/
  theme/
    app_colors.dart        ← 색 토큰 (Color 리터럴은 여기만)
    app_text_styles.dart   ← 타이포 7단
    app_spacing.dart       ← 간격 토큰
    app_radius.dart        ← 모서리 5종
    app_icon_size.dart     ← 아이콘 크기 3종 + hero
    app_elevation.dart     ← 그림자 2종
    app_durations.dart     ← 애니메이션 시간
    app_theme.dart         ← ThemeData 통합 (Pretendard, 토큰 연결)
  widgets/
    app_tappable.dart      ← 탭 피드백 단일 소스
    app_button.dart        ← AppButton
    app_icon_button.dart   ← AppIconButton
    app_card.dart          ← AppCard
    app_list_row.dart      ← AppListRow + AppListGroup
    status_dot.dart        ← StatusDot
    stat_block.dart        ← StatBlock
    app_section_header.dart← AppSectionHeader
    danger_zone.dart       ← DangerZone + DangerAction
    app_app_bar.dart       ← AppAppBar
    app_text_field.dart · app_snack_bar.dart · app_action_sheet.dart · menu_item.dart
    confirm_dialog.dart · slide_to_confirm.dart · update_dialog.dart
    empty_state.dart · user_avatar.dart · tier_avatar.dart · score_card.dart · app_svg.dart
lib/dev/widget_catalog_screen.dart   ← 시각 검증
test/core/design_system_guard_test.dart   ← 금지 패턴 가드
```

---

## 11. 변경 로그

이 섹션은 디자인 시스템에 추가/변경이 있을 때마다 누적합니다.

### 2026-11-26 — UI 리뉴얼 Phase 1~2 완료
"구식이고 AI 느낌" 이라는 평가에서 출발해 버튼·아이콘·박스 테두리·글자를 구체적으로 지목해 다시 만들었다.

- **Phase 1 — 토큰 (화면 파일 수정 없음).**
  - **Color:** surface 3단 + bg, text 3단(`textTertiary` 는 `bg` 위 전용), 빨강을 `danger`(글자) / `dangerSolid`(면)로 분리, tier 7색, medal 3색.
  - **Typography:** 18종 → 7단, Pretendard 번들, w700 상한.
  - **Radius:** 19종 → 5종. **Icon:** 16종 → 3종 + hero, Lucide 단일화. **Elevation:** 2종.
  - 모든 토큰을 `ThemeData` 에 연결해 45개 화면이 한 번에 바뀌었다. 구 토큰은 `@Deprecated` 별칭으로 유지.
- **Phase 2 — 공용 위젯.** `AppTappable`, `AppButton`(5 variant × 3 size), `AppIconButton`, `AppCard`(4 variant, 테두리 없음), `AppListRow` + `AppListGroup`, `StatusDot`, `StatBlock`, `AppSectionHeader`, `DangerZone`, `AppAppBar` 신설. `AppMenuItem` 을 `AppTappable` 기반으로 전환.
- **Guard:** `test/core/design_system_guard_test.dart` 신설 — 테두리·색 리터럴·w800/w900·fontSize 리터럴·직접 탭 요소·Material Icons·radius 리터럴을 CI 에서 막는다. 범위는 `lib/core/widgets`·`lib/core/theme`. `lib/features` 는 수치만 출력(탭 요소 241 · `Border.all` 74 · Color 리터럴 182 · 폐기 색 별칭 137).
- **Catalog:** 모든 토큰과 위젯의 variant × size × state 를 새 위젯만으로 구성. 값이 같아져 거짓이 된 `AppRadius.xs` / `xxl` 스와치 삭제.
- **Fixed:** `ScoreCard` 를 새 토큰으로(w800/w900 제거, 폐기 별칭 제거, 라벨 ellipsis). `StatusDot` 라벨 오버플로 방지. `AppTextField` 라벨·`EmptyState` 를 `AppTextStyles` 로.
- **Documented:** 제약 버그 7건과 해결 패턴(§9.8), 탭 요소 4종 수렴(§9.6), 빨강 1겹(§9.7), `sm` 버튼 터치 영역·`fullWidth:false`·`AppTappable` 비활성 동작·`StatBlock` 균등분할 금지, Phase 6 선행 조건(`deprecated_member_use_from_same_package`).

### 2026-04-26 — 초기 디자인 시스템 정립
- **Added**: `AppSpacing`, `AppRadius`, `AppElevation`, `AppDurations` 토큰
- **Added**: `AppButton` (4 variant × 3 size, loading/disabled 상태)
- **Added**: `AppCard` (3 variant)
- **Added**: `AppTextField`
- **Updated**: `AppTheme`에 `dialogTheme`/`bottomSheetTheme`/`snackBarTheme` 추가
- **Documented**: 본 문서 신설
