# 낚스타 UI 전면 리뉴얼 — 설계 문서

작성일: 2026-11-25
대상: `lib/` 전체 (45개 화면, 164개 dart 파일)
상태: 설계 확정, 구현 계획 대기

---

## 1. 목표

앱 UI가 "올드하고 촌스럽고 AI가 만든 것 같다"는 문제를 해결한다. 원인은 **컬러가 아니라 요소의 형태와 일관성**이다.

사용자가 명시한 불만 항목: **버튼, 아이콘, 박스 테두리, 텍스트.** 특히 빨간 버튼과 리그·대회 관리 화면.

### 성공 기준

정성적 목표를 측정 가능한 게이트로 환산한다. Phase 완료 판정은 아래 수치로 한다.

| 항목 | 현재 | 목표 |
|---|---|---|
| `Border.all` (lib/features) | 85 | 0 |
| 인라인 `Color(0xFF…)` | 372 | 0 (토큰 파일 제외) |
| `Colors.red` / Material 색 직접 사용 | 13 | 0 |
| 사용 중인 radius 값 종류 | 19 | 5 |
| 아이콘 size 값 종류 | 16 | 4 (3 + `EmptyState` 전용 48) |
| fontSize 값 종류 | 18 | 7 |
| `FontWeight.w900` | 16 | 0 |
| 직접 만든 탭 요소 (lib/features) | 266 | **15** (제스처 예외만, §5.1.1) |
| 공용 버튼 위젯 경유 비율 | 23% | ≥ 95% |
| 버튼 내 "아이콘+라벨" 조합 | 134 | ≤ 10 |
| Material Icons 사용 | 150 | 0 |
| `Divider` 위젯 | 46 | ≤ 8 |

### 비범위 (Non-goals)

- **기능 변경 없음.** 화면이 하는 일, 플로우, 라우팅은 그대로 둔다.
- **DB·쿼리·Repository 변경 없음.** Egress 규칙에 영향 주지 않는다.
- **로고·앱 아이콘 교체 없음.** 네온그린 브랜드 컬러 유지.
- **라이트 모드는 Phase 7로 보류.** 그 전까지 `themeMode: ThemeMode.dark` 유지.
- 컬러 팔레트 전면 교체 안 함 (사용자 결정: 앱 로고와 같은 색이라 유지).

---

## 2. 진단 — 측정된 사실

리뉴얼 방향의 근거. 모두 코드에서 직접 측정했다.

### 2.1 버튼이 통일되어 있지 않다 (최우선 원인)

`lib/features` 기준:

```
공용 위젯      AppButton 41 · AppMenuItem 40                    = 81  (23%)
직접 만든 것   GestureDetector 115 · IconButton 61 · TextButton 33
              InkWell 23 · OutlinedButton 20 · ElevatedButton 7
              ListTile 7                                       = 266 (77%)
```

탭 가능한 요소 347개 중 266개가 각자 `Container` + `BoxDecoration`으로 만들어졌다. **radius 19종과 테두리 85건의 출처가 여기다.** 한 곳을 고쳐도 전체에 반영되지 않는다.

`AppButton`을 쓴 41개도 사실상 통일되지 않았다:

```
fullWidth: false 지정   5건   → 59/64가 전체폭
size 지정               13건   → 51/64가 기본 lg = 52px
```

모든 화면이 52px 전체폭 블록 버튼으로 끝난다.

### 2.2 텍스트에 위계가 없다

```
13px:147  14px:105  12px:87  11px:71   → 410건 (전체의 80%)
20px 이상:                      20건
```

fontSize 18종(8·9·10·11·12·13·14·15·16·17·18·19·20·22·24·28·32·36) 사용. 크기 차이가 1~2px이라 위계가 생기지 않는다. 그 보상으로 `w900` 16곳, 10px 이하 라벨 62곳을 썼다. 결과는 "작은 회색 글씨의 평원".

제목 토큰도 20/18/16/15로 간격이 1~2px이고 전부 w800이다. 폰트는 시스템 기본 — `pubspec.yaml:113`에 Pretendard 선언이 주석 처리된 채 남아 있다.

### 2.3 테두리로만 구역을 나눈다

```
Border.all 85건  +  Divider 46건   vs   boxShadow 10건
```

모든 박스가 1px `#27272A` 선으로 둘러싸여 있다. 다크 배경에서 이 선은 배경과 명도가 거의 같아 **정보를 주지 않으면서 화면을 와이어프레임처럼 보이게 한다.**

### 2.4 아이콘이 무분별하다

```
size 16종: 10·11·12·13·14·15·16·18·20·22·24·28·32·36·48·60
체계 혼용: LucideIcons 316 : Material Icons 150 : AppSvg 8
버튼 내 아이콘: 134건
```

`league_detail_screen.dart` 한 파일에 Material 4개(`how_to_reg_rounded`, `block_rounded`, `camera_alt_rounded`)와 Lucide 3개가 섞여 있다. Material 2014 아이콘은 그 자체로 "올드함"의 신호다. "수락하고 참가" 버튼의 사람+체크 아이콘처럼 **라벨을 중복하는 장식**이 대부분이다.

### 2.5 빨강이 한 요소에 여러 겹 쌓인다

`league_manage_screen.dart:1288` — "대회 종료" 버튼:

```dart
foregroundColor: AppColors.error,                          // 1겹
backgroundColor: AppColors.error.withValues(alpha: 0.14),  // 2겹
side: BorderSide(color: AppColors.error.withValues(alpha: 0.6)), // 3겹
Icon(LucideIcons.x, color: AppColors.error),               // 4겹
Text(..., color: AppColors.error),                         // 5겹
```

`personal_record_detail_screen.dart:320`도 같은 패턴(틴트 배경 + 테두리 + 아이콘 + 텍스트 = 4겹). `#EF4444`는 채도가 높아 `#09090B` 위에서 눈에 진동이 생긴다. 추가로 `Colors.red` 직접 사용 13곳.

위험 액션이 일반 액션과 **같은 자리·같은 크기**에 놓여 있어 "저장"과 "회원 탈퇴"가 같은 무게로 보인다. 관리 화면 하나에 빨간 요소가 7개다.

### 2.6 AI가 만든 듯한 반복 패턴

`my_league_screen.dart:338`:

> 1px 테두리 박스 → 작은 아이콘 + 13px 회색 w700 라벨 → **4칸 균등분할** → 각 칸에 16px w900 네온 숫자 + 10px 회색 라벨 → 사이에 1px 세로 구분선

"아이콘+회색라벨 헤더 / 균등분할 스탯 / 세로 구분선 / 작은 강조숫자" 조합이 12개 파일에 반복된다. 숫자(16px)와 라벨(10px) 차이가 6px뿐이라 스탯인데도 작다.

### 2.7 관리 화면이 피드처럼 생겼다

```
league_create_screen.dart   1,780줄
league_manage_screen.dart   1,311줄
```

설정 성격의 화면인데 카드 안에 칩, 칩 옆에 버튼, 버튼에 아이콘, 사이사이 구분선 구조다.

### 2.8 티어 색상이 Material Design 2014 기본 팔레트

`score_card.dart:10-16`:

```
루키 #9E9E9E(Grey 500) · 앵글러 #4CAF50(Green 500) · 프로 #2196F3(Blue 500)
다이아 #00BCD4(Cyan 500) · 마스터 #9C27B0(Purple 500) · 그랜드마스터 #E91E63(Pink 500)
```

전부 2014년 안드로이드 롤리팝 기본 색. 채도가 높고 서로 어울리지 않는 무지개 조합이다. 같은 파일 `_gmTextColors = [#EE0000, #FF8800, #FFCC00]`도 순수 원색.

---

## 3. 확정된 방향

### 3.1 요소 언어

**기반 (전역): "면으로 구분"**
테두리를 전부 없애고 **배경 밝기 3단**으로만 구역을 나눈다. radius·아이콘·타이포를 소수의 토큰으로 수렴시킨다. 숫자를 키워 텍스트에 실제 위계를 만든다. 전체폭 버튼은 화면당 1개.

→ 토큰 교체만으로 45개 화면이 동시에 개선된다. 가성비가 가장 높다.

**강조 (핵심 3화면): "에디토리얼"**
피드 · 리그 상세 · 랭킹에만 적용. 핵심 숫자를 40~48px로 키우고 균등분할 대신 비대칭 2:1 그리드를 쓴다. 사진은 풀블리드. **네온그린을 화면당 2곳 이하로 제한**해서 오히려 더 강하게 보이게 한다.

**관리형 화면: "리스트 우선"**
리그 관리 · 리그 생성 · 프로필 수정 · 팀 관리는 "섹션 + 로우" 구조로 통일. 로우는 좌측 라벨 / 우측 값 또는 화살표. 전체폭 버튼은 하단 1개(저장/다음)만.

→ 부수 효과로 파일이 절반 이하로 줄고, 새 설정 추가가 로우 1개 추가로 끝난다.

### 3.2 전역 금지 규칙

구현 중 예외 없이 적용한다. Phase 완료 시 grep으로 검증한다.

| 금지 | 대체 |
|---|---|
| `Border.all` / `BorderSide` | 배경 밝기 차이 (surface 토큰) |
| `Divider` 위젯 | 간격(`AppSpacing`) 또는 `AppListGroup` 내부 hairline |
| 인라인 `Color(0xFF…)` | `AppColors` 토큰 |
| `Colors.red` / `Colors.grey[n]` 등 Material 색 | `AppColors` 토큰 |
| `FontWeight.w900` | `w700` 상한 |
| `GestureDetector` / `InkWell` 직접 사용 | `AppTappable` 또는 상위 4개 위젯 |
| `ElevatedButton` / `OutlinedButton` / `TextButton` | `AppButton` |
| `IconButton` | `AppIconButton` |
| `ListTile` | `AppListRow` |
| 버튼 내 "아이콘 + 라벨" 조합 | 라벨만 (예외 3가지는 §5.1) |
| Material Icons (`Icons.*`) | `LucideIcons.*` |
| 균등분할 스탯 블록 + 세로 구분선 | `StatBlock` (비균등) |
| 빨강 2겹 이상 | 요소당 1겹 (§4.1) |
| `BorderRadius.circular(임의값)` | `AppRadius` 토큰 5개 |

---

## 4. 토큰 설계

모든 값은 `lib/core/theme/` 에만 정의한다. 화면에서 직접 색·크기를 정하지 않는다.

### 4.1 Color (`app_colors.dart`)

**Surface — 3단 + 입력**

| 토큰 | Hex | 역할 |
|---|---|---|
| `bg` | `#09090B` | scaffold 배경 (유지) |
| `surface1` | `#141417` | 카드, 리스트 그룹 |
| `surface2` | `#1C1C21` | 카드 안의 박스, secondary 버튼, 눌림 상태 |
| `surface3` | `#26262C` | 입력 필드, hairline (필요한 곳만) |

기존 `darkSurface #18181B` / `darkSurface2 #27272A`를 대체한다. 3단을 확보해 테두리 없이 깊이를 만드는 것이 핵심이다.

**분리 기준은 휘도 배율 1.5배 이상.** 인접 단의 실제 값:

| 단계 | 휘도 | 인접 배율 |
|---|---|---|
| `bg` → `surface1` | 0.00278 → 0.00711 | **2.56×** |
| `surface1` → `surface2` | 0.00711 → 0.01187 | **1.67×** |
| `surface2` → `surface3` | 0.01187 → 0.01980 | **1.67×** |

WCAG 명암비는 **이 용도에 쓰지 않는다.** 공식의 `+0.05` 항이 저휘도에서 지배해 어떤 다크 ladder도 1.0~1.15로 압축된다 — 같은 식으로 재면 GitHub dark(`#0d1117`→`#161b22`)가 1.094, Linear(`#101012`→`#18181b`)가 1.073이고 본 ladder는 1.082다. 세 값이 사실상 구분되지 않으므로 임계값을 세울 수 없다. 휘도 배율로 재면 본 ladder가 2.56× / 1.67× / 1.67×로 GitHub(1.95×)·Linear(1.77×)보다 낫다.

명암비는 **텍스트 가독성**(§ 아래 Text 표)에만 쓴다 — 그쪽은 전경·배경 휘도 차가 커서 공식이 정상 작동한다.

**Text — 3단**

| 토큰 | Hex | `bg` 대비 | `surface1` 대비 | `surface2` 대비 | 역할 |
|---|---|---|---|---|---|
| `textPrimary` | `#FAFAFA` | 19.06:1 | 17.41:1 | 16.26:1 | 본문, 제목 |
| `textSecondary` | `#8A8A93` | 5.87:1 | 5.36:1 | 5.01:1 | 서브텍스트, 라벨 |
| `textTertiary` | `#7A7A84` | 4.68:1 | 4.28:1 | 3.99:1 | 마이크로 라벨(10px w700 대문자) 전용 |

WCAG 2.1 상대휘도 공식으로 계산한 값이다.

**`textTertiary` 사용 제약:** `bg`(`#09090B`) 위에서만 AA(4.5:1)를 통과한다. `surface1`/`surface2` 위에서는 4.28:1 / 3.99:1로 미달하므로 **카드 안에서는 `textSecondary`를 쓴다.** 또한 의미 전달에 필수적인 텍스트에는 쓰지 않는다 (섹션 라벨 등 중복 정보 전용).

**Accent — 유지**

| 토큰 | Hex | 역할 |
|---|---|---|
| `accent` | `#00FF88` | 브랜드 (= 기존 `neonGreen`) |
| `accentDim` | `#00CC6A` | 2차 상태 |
| `onAccent` | `#000000` | accent 위 텍스트 |

사용 제한: **에디토리얼 화면은 화면당 2곳 이하.** 글로우 섀도우 금지 (`main_screen.dart`의 FAB `blurRadius:10` 제거).

**Semantic — 빨강을 2토큰으로 분리**

| 토큰 | Hex | 역할 |
|---|---|---|
| `danger` | `#FF8A8A` | **빨강 기본값.** 텍스트, 아이콘, 3px 선 |
| `dangerSolid` | `#C9453F` | 면 채움 전용. 최종 확인 다이얼로그에서만 |
| `warning` | `#E8B45A` | 경고 (기존 `#F59E0B` 채도 하향) |
| `success` | `#00FF88` | accent와 통합 (기존 `#22C55E` 폐기) |
| `info` | `#6FA8C7` | 안내 (기존 `#3B82F6` 채도 하향) |
| `live` | `#FF6B6B` | 실시간 배지 점 (기존 `#FF3B30`) |

기존 `error #EF4444`는 폐기. `danger`가 밝고 채도가 낮아 `#09090B` 위에서 진동하지 않는다.

**빨강 사용 규칙 (요소당 1겹)**

한 요소에 빨강은 **한 가지 방식으로만** 적용한다.

- 허용: 텍스트만 빨강 / 좌측 3px 선만 빨강 / 6px 점만 빨강
- 금지: 틴트 배경 + 테두리 조합, 배경과 텍스트 동시 빨강, 아이콘과 텍스트 동시 빨강
- 상태 표시(거부/대기/승인)는 **6px 점 + 중성 회색 텍스트.** 색 틴트 칩 폐지
- 면 채움(`dangerSolid`)은 최종 확인 다이얼로그 1곳에서만

**Tier — Material 2014 팔레트 전면 교체**

회색 → 블루 → 바이올렛 → 로즈 → 골드의 단일 색상환 진행. 명도·채도를 맞춰 서로 어울리게 한다. accent(`#00FF88`)와 충돌하지 않도록 녹색 계열을 쓰지 않는다.

| 티어 | 기준 점수 | 현재 | 신규 |
|---|---|---|---|
| 루키 | < 300 | `#9E9E9E` | `#8A8A93` |
| 앵글러 | < 800 | `#4CAF50` | `#6FA8C7` |
| 프로 | < 2,000 | `#2196F3` | `#5B8FE0` |
| 다이아몬드 | < 5,000 | `#00BCD4` | `#7D7BE8` |
| 마스터 | < 10,000 | `#9C27B0` | `#A86FD4` |
| 그랜드마스터 | < 20,000 | `#E91E63` | `#E07A9B` |
| 레전드 | ≥ 20,000 | `#FFD700` | `#E8B45A` |

`_gmTextColors` / `_legendTextColors`의 순수 원색 그라데이션도 폐기하고 단색 + 명도 변화로 대체한다.

**Medal — 채도 하향**

| 토큰 | 현재 | 신규 |
|---|---|---|
| `gold` | `#FFD700` | `#E8B45A` |
| `silver` | `#B0BEC5` | `#B8BCC4` |
| `bronze` | `#CD7F32` | `#C08552` |

**Team colors — 유지**

`league_teams.color`에 저장되는 키라 변경 금지. 6색 그대로 둔다.

### 4.2 Typography (`app_text_styles.dart`)

**폰트: Pretendard 적용.** `pubspec.yaml:113-119`의 주석을 해제하고 `assets/fonts/`에 파일을 넣는다. Regular(400) / Medium(500) / SemiBold(600) / Bold(700) 4종.

> 선행 작업: Pretendard 폰트 파일 확보가 필요하다 (OFL 라이선스, 무료). Phase 1 착수 전 사용자 확인 사항.

**7단 스케일.** 사용 중인 18종을 7종으로 줄인다. **인접 쌍이 모두 2px 이상 차이난다** — 1px 차이는 위계를 만들지 못하면서 종류만 늘린다.

| 토큰 | Size | Weight | letter-spacing | 용도 |
|---|---|---|---|---|
| `display` | 40 | w700 | -0.045em | 에디토리얼 핵심 숫자 (순위, 총 마리수) |
| `h1` | 28 | w700 | -0.035em | 화면 제목, 큰 숫자 |
| `h2` | 20 | w700 | -0.03em | 섹션 제목, 카드 제목 |
| `h3` | 17 | w600 | -0.02em | 리스트 섹션 헤더, 로우 제목 |
| `body` | 15 | w500 | -0.01em | 기본 본문, 버튼 라벨(lg) |
| `bodySm` | 13 | w500 | 0 | 보조 본문, 로우 서브텍스트, 메타정보, 시간, 버튼 라벨(sm) |
| `label` | 10 | w700 | +0.09em | 대문자 마이크로 라벨 |

**폐기: 8 · 9 · 11 · 12 · 14 · 16 · 18 · 19 · 22 · 24 · 32 · 36px, 그리고 w800 · w900 전부.**

12px(87건)을 폐기한 이유: 13px(147건)과 1px 차이라 두 크기가 나란히 있어도 위계가 생기지 않는다. 이 1px 쌍이 "텍스트 80%가 11~14px에 뭉쳐 있다"는 문제의 일부였다.

Pretendard는 w700에서 이미 충분히 무겁다. w800 이상은 한글 자모가 뭉개진다.

**마이그레이션 매핑**

| 현재 | → | 비고 |
|---|---|---|
| 8, 9, 10px | `label` (10) | |
| 11, 12px | `bodySm` (13) | 71 + 87 = 158건. **상향** |
| 13px | `bodySm` (13) | 147건, 그대로 |
| 14, 15px | `body` (15) | 105 + 33 = 138건. **상향**이 포인트 |
| 16, 17, 18px | `h3` (17) 또는 `h2` (20) | 문맥에 따라 선택 |
| 19, 20, 22, 24px | `h1` (28) 또는 `h2` (20) | 제목이면 h1로 **상향** |
| 28, 32, 36px | `display` (40) | 숫자 강조면 상향 |

14px → 15px 상향과 20px → 28px 상향이 "작은 글씨의 평원"을 깨는 핵심이다.

### 4.3 Radius (`app_radius.dart`)

**19종 → 5종.**

| 토큰 | Value | 용도 |
|---|---|---|
| `sm` | 10 | 작은 칩, sm 버튼, 인라인 박스 |
| `md` | 14 | md/lg 버튼, 입력 필드, 리스트 그룹 |
| `lg` | 18 | 카드, 큰 컨테이너 |
| `xl` | 28 | 바텀시트, 다이얼로그 |
| `pill` | 9999 | 상태 pill, SlideToConfirm |

> 브레인스토밍 중 "3종"으로 언급했으나, 버튼 3사이즈에 radius를 차등 적용하려면 최소 5종이 필요하다. 19 → 5로 확정한다.

폐기: 2 · 3 · 4 · 5 · 6 · 7 · 8 · 9 · 11 · 12 · 15 · 16 · 20 · 22

### 4.4 Icon (`app_icons.dart` — 신설)

**Lucide 단일화.** Material Icons 150건 전부 교체.

| 토큰 | Size | 용도 |
|---|---|---|
| `iconSm` | 16 | 인라인, 로우 내부 |
| `iconMd` | 20 | 기본, AppIconButton |
| `iconLg` | 24 | 바텀네비, 강조 |

stroke width `1.6` 통일. 16종 → 3종 + 일러스트 예외 1종.

폐기: 10 · 11 · 12 · 13 · 14 · 15 · 18 · 22 · 28 · 32 · 36 · 60

**예외:** 빈 상태 일러스트용 `iconHero` 48 — `EmptyState` 내부에서만 쓴다. 화면에서 직접 호출 금지.

### 4.5 Spacing (`app_spacing.dart`)

4pt 그리드 유지. 섹션 간 호흡을 위해 큰 값을 추가한다.

- 기존 유지: `xxs 2` ~ `mega 40`
- 추가: `section 32` (섹션 사이), `block 48` (위험 구역 분리)
- 카드 패딩 `card` 14 → **16** (현재 14는 어중간하다)
- 리스트 로우 패딩: `listRow` = `symmetric(horizontal: 16, vertical: 13)`

### 4.6 Elevation (`app_elevation.dart`)

**섀도우를 거의 쓰지 않는다.** surface 3단으로 깊이를 표현하므로 `boxShadow`는 다음 2곳만 허용한다.

- 바텀시트 / 다이얼로그 (모달이 떠 있음을 알림)
- 상단 스낵바 배너

`main_screen.dart`의 FAB accent 글로우(`blurRadius:10, alpha:0.5`)는 제거한다. 네온 글로우는 "AI 템플릿"의 직접적 신호다.

---

## 5. 컴포넌트 설계

### 5.1 탭 가능한 요소 — 4개 위젯으로 수렴

**이 섹션이 "버튼을 통일해서 한 번에 수정 가능하게" 요구사항의 핵심이다.**

`lib/features`의 모든 탭 요소는 아래 4개 중 하나를 경유한다. 직접 `GestureDetector` / `InkWell`을 쓰지 않는다.

```
AppTappable          — 저수준 기반. 눌림/비활성/햅틱/히트영역을 한 곳에서 정의
 ├─ AppButton        — 라벨이 있는 버튼
 ├─ AppIconButton    — 아이콘만 있는 버튼
 └─ AppListRow       — 탭 가능한 리스트 행
```

`AppMenuItem`(40건, 액션시트 전용)은 이미 공용 위젯이므로 유지하되 내부를 `AppTappable` 기반으로 바꾼다.

#### 5.1.1 직접 만든 탭 요소 266건 — 전수 처리 계획

**"따로 만들어진 것은 코드에서 삭제"** 요구사항의 실행 내역이다. 삭제와 치환을 구분한다.

**A. 삭제 — 128건.** 공용 위젯과 역할이 중복되는 Material 버튼. 치환하면 코드가 순감한다.

| 위젯 | 건수 | → |
|---|---|---|
| `IconButton` | 61 | `AppIconButton` |
| `TextButton` | 33 | `AppButton(variant: quiet)` |
| `OutlinedButton` | 20 | `AppButton(variant: secondary)` |
| `ElevatedButton` | 7 | `AppButton(variant: primary)` |
| `ListTile` | 7 | `AppListRow` |

`app_theme.dart`의 `elevatedButtonTheme`도 함께 제거한다 (더 이상 참조되지 않음).

**B. 치환 — 약 123건.** `onTap`만 쓰는 `GestureDetector`(115) / `InkWell`(23) 중 제스처용을 제외한 것. 기능은 그대로 두고 `AppTappable`로 감싼다. 눌림 반응·히트 영역·비활성 처리가 한 곳으로 모인다.

**C. 예외 유지 — 15건.** 실제 제스처를 처리하므로 `GestureDetector`가 정당하다. `AppTappable`로 바꾸지 않는다.

```
onPan 4 · onVerticalDrag 3 · onDoubleTap 5 · onLongPress 3
```

| 파일 | 제스처 |
|---|---|
| `core/widgets/slide_to_confirm.dart` | 수평 드래그 |
| `feed/widgets/fullscreen_image_viewer.dart` | 핀치줌, 드래그 닫기 |
| `feed/widgets/fullscreen_video_viewer.dart` | 드래그 닫기 |
| `feed/widgets/post_image_carousel.dart` | 스와이프, 더블탭 좋아요 |
| `feed/widgets/feed_video_player.dart` | 탭 재생/일시정지 |
| `dm/screens/dm_list_screen.dart` | 스와이프 액션 |
| `notifications/screens/notification_screen.dart` | 스와이프 액션 |

**검증:** Phase 6 완료 시 `lib/features`의 `GestureDetector` + `InkWell` + `IconButton` + `TextButton` + `OutlinedButton` + `ElevatedButton` + `ListTile` 합계가 **15건 이하**여야 한다 (= C의 예외만 남음). 266 → 15.

**AppTappable (신설)**

모든 탭 피드백의 단일 소스. 여기만 고치면 앱 전체의 눌림 반응이 바뀐다.

```dart
AppTappable({
  required Widget child,
  VoidCallback? onTap,
  BorderRadius? radius,      // 리플 클리핑
  bool enabled = true,
  EdgeInsets? minHitArea,    // 44x44 미달 시 자동 확장
})
```

- 눌림: scale 0.98 + `surface2` 오버레이 (Material 리플 대신 — 리플이 "Flutter 기본 앱" 신호다)
- 비활성: opacity 0.45
- 최소 히트 영역 44×44 보장
- duration `AppDurations.instant` (100ms)

**AppButton (개편)**

| 항목 | 현재 | 신규 |
|---|---|---|
| 높이 | 52 / 44 / 36 | **48 / 40 / 32** |
| `fullWidth` 기본값 | **true** | **false** |
| radius | 12 고정 | `md`(14) / `md`(14) / `sm`(10) |
| 폰트 | 16 / 14 / 13 w700 | `body`(15) / `body`(15) / `caption`(12) w700 |

variant 재정의:

| variant | 배경 | 텍스트 | 용도 |
|---|---|---|---|
| `primary` | `accent` | `onAccent` | 주 액션. **화면당 1개** |
| `secondary` | `surface2` | `textPrimary` | 보조. 테두리 없음 |
| `quiet` | 없음 | `textSecondary` | 3차 (취소 등) |
| `danger` | 없음 | `danger` | 파괴적 액션 |
| `dangerSolid` | `dangerSolid` | `#FFFFFF` | 최종 확인 다이얼로그 전용 |

- **폐기: `destructive`**(빨간 채움) → `danger`로 대체
- **폐기: `outline`**(20건) → `secondary`로 흡수
- **폐기: `tone`** 파라미터 → variant로 표현

`icon` 파라미터는 남기되 사용을 3가지 예외로 제한한다 (134건 → ≤10건):

1. 아이콘이 의미를 추가하는 경우 (외부링크 ↗, 복사, 공유)
2. 로딩 → 완료 상태 전환
3. 라벨 없는 아이콘 버튼 → `AppIconButton`을 쓴다

주/보조 구분은 **아이콘이나 색이 아니라 크기와 폭 비율(1:2)로** 한다.

**AppIconButton (신설)**

`IconButton` 61건을 흡수한다.

```dart
AppIconButton({
  required IconData icon,     // Lucide only
  required VoidCallback? onTap,
  AppIconButtonSize size = md, // sm 32 / md 40
  Color? color,                // 기본 textSecondary
  bool filled = false,         // true면 surface2 배경
  String? semanticLabel,       // 접근성 필수
})
```

**AppListRow (신설)**

`ListTile` 7건 + 관리 화면의 버튼·카드를 흡수한다. 관리형 화면 재구성의 기본 단위.

```dart
AppListRow({
  required String label,
  String? subtitle,            // 결과 설명 또는 현재 상태
  String? value,               // 우측 값
  Widget? trailing,            // 기본 chevron
  VoidCallback? onTap,
  bool danger = false,         // label을 danger 색으로 (텍스트 1겹)
})
```

좌: `h3`(17 w600) 라벨 + `bodySm`(13) 서브텍스트 / 우: `body`(15) 값 또는 chevron.

**AppListGroup (신설)**

`AppListRow`들을 묶는 컨테이너. `surface1` 배경, radius `md`(14). 로우 사이에만 `surface3` 1px hairline. 그룹 외곽에는 테두리 없음.

### 5.2 AppCard (개편)

| 항목 | 현재 | 신규 |
|---|---|---|
| 기본 배경 | `darkSurface #18181B` | `surface1 #141417` |
| 테두리 | 라이트모드 기본 + `borderColor` 37건 | **제거** |
| 기본 radius | `lg` 16 | `lg` 18 |
| 기본 패딩 | 14 | 16 |

variant 재정의:

| variant | 배경 | 비고 |
|---|---|---|
| `plain` | `surface1` | 기본 |
| `inset` | `surface2` | 카드 안의 박스 |
| `accentEdge` | `surface1` + 좌측 3px `accent` | 진행 중 리그 등 |
| `dangerEdge` | `surface1` + 좌측 3px `danger` | 거부·경고 배너 |

- **폐기: `outlined`**(테두리만) → `plain`
- **폐기: `tinted`**(accent 틴트) → `accentEdge`
- `borderColor` / `borderWidth` 파라미터 제거

틴트 배경을 없애고 좌측 선으로 바꾸는 것이 "빨강 4겹" 문제의 해법이다.

### 5.3 신규 컴포넌트

**StatusDot** — 상태 표시. 색 틴트 칩(`InfoChip` 등)을 대체한다.

```dart
StatusDot(label: '거부', status: StatusKind.danger)
```

6px 점 + `bodySm`(13 w600) **중성 회색** 텍스트. 점만 색을 갖는다. `danger` / `warning` / `success` / `neutral` 4종.

**StatBlock** — 균등분할 스탯을 대체한다.

```dart
StatBlock(value: '47', unit: '마리', label: '총 마리수', emphasis: StatEmphasis.primary)
```

- `primary`: `display`(40) 또는 `h1`(28)
- `secondary`: `h2`(20)
- `tertiary`: `body`(15)

**균등분할 금지.** 한 블록 안에서 primary 1개 + secondary/tertiary 나머지로 비대칭 구성한다. 세로 구분선 사용 금지, 간격으로 분리.

**AppSectionHeader** — `SectionLabel` 대체.

`h3`(17 w600) 제목 + 우측 보조값. 대문자 `label`(10) 스타일은 에디토리얼 화면 전용.

**DangerZone** — 위험 액션 격리 컨테이너.

화면 스크롤 맨 아래, `AppSpacing.block`(48) 간격 뒤에 배치. `label`(10 대문자) "위험 구역" 헤더 + `AppListGroup`(각 로우 `danger: true`). 각 로우에 결과를 `subtitle`로 한 줄 설명한다.

**AppScaffold / AppAppBar** — AppBar 40곳 개별 구현을 흡수.

`h2`(20 w700) 타이틀, 액션 간격 통일, `scrolledUnderElevation: 0`, 뒤로가기 아이콘 Lucide 통일.

### 5.4 폐기 대상

| 위젯 | 처리 |
|---|---|
| `InfoChip` / `InfoChipFilled` | → `StatusDot` 또는 인라인 텍스트 |
| `SectionLabel` | → `AppSectionHeader` |
| `StatNumber` / `StatBox` | → `StatBlock` |
| `score_card.dart`의 `_gmTextColors` / `_legendTextColors` | 삭제 (단색 + 명도 변화) |

유지: `AppTextField`, `UserAvatar`, `TierAvatar`(색만 교체), `EmptyState`, `AppSnackBar`, `ConfirmDialog`, `SlideToConfirm`, `AppActionSheet`, `AppMenuItem`, `UpdateDialog`, `AppSvg`.

---

## 6. 화면 적용 방침

| 그룹 | 화면 | 언어 |
|---|---|---|
| **에디토리얼** | 피드, 리그 상세, 랭킹 | §3.1 강조. 핵심 숫자 `display`, 비대칭 2:1, 풀블리드, accent 2곳 이하 |
| **리스트형** | 리그 관리, 리그 생성, 프로필 수정, 팀 관리, 설정류 | §3.1 관리형. `AppListGroup` + `AppListRow`, 하단 버튼 1개, `DangerZone` |
| **기본** | 나머지 37개 화면 | §3.1 기반. 토큰 교체 + 공용 위젯 전환만 |

### 6.1 큰 파일 분리

토큰만 바꿔서는 손댈 수 없는 파일들이다. 해당 Phase에서 함께 분리한다.

| 파일 | 현재 | 분리 방향 |
|---|---|---|
| `feed_screen.dart` | 1,575줄 | `feed_app_bar` / `post_card` / `comment_sheet` / `comment_tile` 4개로 |
| `league_create_screen.dart` | 1,780줄 | 리스트형 전환 + 단계별 섹션 위젯 분리 |
| `league_manage_screen.dart` | 1,311줄 | 리스트형 전환 + `DangerZone` 분리 |
| `my_league_screen.dart` | 1,546줄 | 탭별 위젯 분리 |

---

## 7. 구현 순서

의존성을 기준으로 배치했다. **뒤 단계가 앞 단계를 다시 건드리지 않는다.**

> **구현 계획 분할:** 7개 Phase 전체를 하나의 구현 계획으로 쓰면 너무 커진다. **Phase 1~2(토큰 + 공용 위젯)를 첫 번째 구현 계획으로** 작성하고, 이후 Phase는 앞 단계 결과를 보고 각각 별도 계획을 만든다. Phase 1~2가 뒤의 모든 작업의 기반이고, 여기서 위젯 API가 확정되어야 Phase 3~6의 치환 작업을 정확히 계획할 수 있다.

### Phase 1 — 토큰

`lib/core/theme/` 6개 파일 + `pubspec.yaml`(폰트) + `docs/DESIGN_SYSTEM.md`.

Pretendard 적용, 타이포 8단, surface 3단, 빨강 2토큰, 티어색 교체, radius 5종, 아이콘 3종.

기존 토큰 이름을 바로 지우지 않고 `@Deprecated`로 남겨 Phase 6까지 컴파일이 깨지지 않게 한다.

**게이트:** `flutter analyze` 통과. `widget_catalog_screen`에서 토큰 시각 확인.

### Phase 2 — 공용 위젯

`AppTappable` 신설 → `AppButton` / `AppIconButton` / `AppListRow` / `AppListGroup` 개편·신설 → `AppCard` 개편 → `StatusDot` / `StatBlock` / `AppSectionHeader` / `DangerZone` / `AppAppBar` 신설.

`widget_catalog_screen.dart`에 전부 추가해 시각 검증 가능하게 한다.

**게이트:** 카탈로그 화면에서 모든 variant × size 확인. 기존 화면은 아직 안 건드림.

### Phase 3 — 셸

`main_screen.dart` 바텀네비 + FAB(글로우 제거), `AppAppBar`로 AppBar 40곳 전환, TabBar 테마.

**게이트:** 5개 탭 이동 + AppBar 40곳 시각 확인.

### Phase 4 — 에디토리얼 3화면

피드 → 리그 상세 → 랭킹. `feed_screen.dart` 분리를 함께 처리.

**게이트:** `docs/REGRESSION_TEST.md`의 피드·리그·랭킹 항목 통과.

### Phase 5 — 리스트형 화면

리그 관리 → 리그 생성 → 팀 관리 → 프로필 수정. `DangerZone` 적용, 파일 분리.

**게이트:** 리그 생성·관리 전체 플로우 회귀 테스트. 위험 액션이 `SlideToConfirm`을 거치는지 확인.

### Phase 6 — 잔여 화면 정리

나머지 37개 화면의 토큰 이탈 일괄 정리. `Color(0xFF…)` 372건, `Border.all` 85건, `Divider` 46건, Material Icons 150건.

**직접 만든 탭 요소 266건을 §5.1.1에 따라 전부 처리한다** — 128건 삭제, 123건 `AppTappable` 치환, 15건 제스처 예외 유지.

Phase 1의 `@Deprecated` 토큰과 `app_theme.dart`의 `elevatedButtonTheme`을 제거한다. 폐기 대상 위젯(`InfoChip`, `SectionLabel`, `StatNumber`, `StatBox`)도 이 단계에서 파일째 삭제한다.

**게이트:** §1의 모든 수치 목표 달성. `flutter analyze` 경고 0. 폐기 위젯 import 0건.

> **Phase 6 선행 조건 — 폐기 토큰 worklist 확보.**
> `@Deprecated` 주석만으로는 마이그레이션 신호가 **전혀 나오지 않는다.**
> `deprecated_member_use_from_same_package` 는 Dart 기본 진단이 아니라 린트
> 규칙이고 `package:flutter_lints/flutter.yaml` 에 들어 있지 않다. 실측 결과
> `lib/features` 에 구 토큰 참조가 72건 있는데 `flutter analyze` 는 0건을
> 보고했다. Phase 6 착수 시 `analysis_options.yaml` 에 아래를 켜서 worklist 를
> 확보한다.
>
> ```yaml
> linter:
>   rules:
>     deprecated_member_use_from_same_package: true
> ```
>
> Phase 1~5 에서는 켜지 않는다 — 72건 이상의 info 가 모든 Task 의 analyze
> 검증을 가리는데, 그 Phase 들은 features 코드를 마이그레이션하지 않으므로
> 아무 값도 사지 못한다. 그 구간의 실질 신호는 §8.1 의 grep 게이트다.

### Phase 7 — 라이트 모드 결정

유지할지 삭제할지 결정한다. 유지하면 모든 신규 위젯에 라이트 분기를 검증하고, 삭제하면 `isDark` 분기와 `lightTheme`을 제거해 코드가 상당히 줄어든다.

**이 결정을 마지막에 두는 이유:** Phase 1~6 동안 `ThemeMode.dark` 고정이므로 라이트 모드가 작업을 막지 않는다. 신규 위젯이 전부 나온 뒤에 비용을 보고 판단하는 게 정확하다.

### Phase 1만 끝내도

45개 화면이 폰트·타이포 위계·색으로 동시에 바뀐다. 여기서 멈춰도 의미가 있는 구조로 순서를 잡았다.

---

## 8. 검증

### 8.1 자동 (수치 게이트)

§1의 표를 grep으로 측정한다. Phase 완료 시마다 실행한다.

```bash
grep -rno 'Border\.all' lib/features --include='*.dart' | wc -l        # 목표 0
grep -rno 'Color(0x' lib --include='*.dart' | wc -l                     # 목표 0 (토큰 제외)
grep -rnoE '\bIcons\.' lib --include='*.dart' | wc -l                   # 목표 0
grep -rhoE 'BorderRadius\.circular\([0-9.]+\)' lib | sort -u | wc -l    # 목표 5
grep -rno 'FontWeight.w900' lib --include='*.dart' | wc -l              # 목표 0
```

### 8.2 시각

- `lib/dev/widget_catalog_screen.dart` — 모든 공용 위젯의 variant × size × state
- 실기기 다크 모드 확인 (라이트는 Phase 7까지 보류)

### 8.3 회귀

`docs/REGRESSION_TEST.md`(260줄)를 Phase 4·5·6 완료 시 실행한다. UI만 바꾸므로 기능 회귀가 없어야 한다.

---

## 9. 위험과 완화

| 위험 | 완화 |
|---|---|
| 45개 화면 동시 변경으로 회귀 발생 | Phase별로 나누고, 각 Phase마다 `REGRESSION_TEST.md` 해당 항목 실행 |
| Phase 1에서 토큰 이름 변경 시 전체 컴파일 실패 | 기존 토큰을 `@Deprecated`로 유지, Phase 6에서 제거 |
| 14px → 15px 상향으로 좁은 화면 텍스트 넘침 | Phase 6에서 소형 기기(SE 3세대 375pt) 확인 |
| Pretendard 폰트 파일 미확보 | Phase 1 착수 전 확인. 미확보 시 시스템 폰트로 Phase 1 진행하고 폰트만 나중에 추가 (타이포 스케일은 폰트와 독립) |
| 티어 색상 변경이 사용자에게 혼란 | 티어 **이름과 점수 기준은 그대로** 두고 색만 바꾼다 |
| 에디토리얼 화면이 조과 사진 품질에 의존 | 사진 없는 게시물용 폴백 레이아웃을 Phase 4에서 함께 설계 |

---

## 10. 사용자 확인 필요 사항

Phase 1 착수 전에 답이 필요하다.

1. **Pretendard 폰트 파일** — `assets/fonts/`에 넣을 파일을 받을 수 있는지, 아니면 내가 다운로드할지. (OFL 라이선스, 상용 무료)
2. **`success` 색을 accent(`#00FF88`)로 통합** — 성공과 브랜드가 같은 색이 된다. 분리가 필요하면 별도 톤을 지정한다.
3. **티어 신규 색상 7개** — §4.1 표의 값으로 진행할지.
