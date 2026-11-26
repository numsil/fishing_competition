# UI 리뉴얼 Phase 1~2 — 인수인계

브랜치 `feat/ui-renewal-phase1-2` (커밋 41개) 작업 중 내려진 판정과 다음 Phase 로
넘긴 항목을 모았다. 상세 근거는 각 커밋 메시지에 있다.

- Spec: `docs/superpowers/specs/2026-11-25-ui-renewal-design.md`
- Plan: `docs/superpowers/plans/2026-11-25-ui-renewal-phase1-2.md`
- 디자인 시스템: `docs/DESIGN_SYSTEM.md` (§9.8 제약 처리를 먼저 읽을 것)

## Phase 3 착수 전 알아야 할 것

1. **가드 테스트가 CI 에서 돌지 않는다.** `.github/workflows/build.yml` 에
   `flutter test` 단계가 없다. 래칫은 로컬 `flutter test` 에서만 작동한다.
   CI 에 붙이는 것은 릴리스 파이프라인 변경이라 사용자 결정으로 남겼다.
2. **`@Deprecated` 는 마이그레이션 신호를 주지 않는다.**
   `deprecated_member_use_from_same_package` 가 `flutter_lints` 에 없다.
   실측(2026-11-26): `lib/features` 에 색 별칭 237줄/44파일 + 타이포 52 +
   버튼 variant 18 ≈ 307건, 경고 0건. Phase 6 착수 시 린트를 켜서 worklist 를 얻는다.
3. **별칭 치환은 이름 바꾸기가 아니라 의미 판단이다.** `error` 는 면에도 쓰이던
   빨강이고 `danger` 는 텍스트 전용이다. 글자는 `danger`, 면은 `dangerSolid` +
   `onDanger`. 이걸 놓쳐 스낵바·확인창 대비가 1.34:1 까지 떨어진 사례가 있었다
   (커밋 dfbfd86 에서 수정).
4. **새 공용 위젯은 tight·loose 폭 양쪽에서 테스트한다.** 이 브랜치에서 제약 버그가
   7건 나왔고 전부 같은 계열이다. `DESIGN_SYSTEM.md` §9.8 에 패턴과 해법이 있다.

## 작업 중 내려진 판정 (37건)

### 1.
```
Ruling: git worktree 대신 현재 작업트리에 feat/ui-renewal-phase1-2 브랜치를 만들었다 —
  .env(gitignored)와 ios/Pods 가 현재 트리에만 있어 worktree 에서는 flutter 빌드·실행
  검증(Task 5 Step 8, Task 14 Step 7)이 불가능하다. 비용: develop 과 물리적으로 같은
  트리를 쓰므로, 중단 시 브랜치 전환으로 정리해야 한다(파일 유실 위험은 없다).

```

### 2.
```
Ruling: Task 7·9 가 "제거한 파라미터를 쓰는 lib/features 호출부에서 해당 인자만
  삭제"하라고 했으나 Global Constraints 의 "lib/features 수정 금지"와 모순한다.
  → **제거하려던 파라미터를 @Deprecated 로 남기고 무시한다.** 계획이 AppCard.borderColor
  에 이미 쓴 방식과 같다. 대상: AppButton 의 tone / disabledColor / disabledLabelColor /
  elevation, AppCard 의 borderWidth / tintColor / tintAlpha / boxShadow.
  근거: 계획의 핵심 메커니즘이 "@Deprecated 별칭으로 컴파일 유지"이고, lib/features 를
  건드리면 Phase 2 의 diff 에 기능 코드가 섞여 리뷰 범위가 흐려진다.
  비용: AppButton·AppCard 가 Phase 6 까지 죽은 파라미터 8개를 들고 다닌다(동작 영향 없음).

```

### 3.
```
Ruling: Task 7 이 dangerSolid variant 전경색에 Color(0xFFFFFFFF) 리터럴을 쓰는데
  "Color 리터럴은 app_colors.dart 에만" 제약을 위반하고 Task 14 가드 테스트도 실패시킨다.
  → **Task 1 에 AppColors.onDanger = Color(0xFFFFFFFF) 토큰을 추가**하고 Task 7 이
  이를 참조한다. onAccent 와 같은 역할의 토큰이라 체계상 자연스럽다.
  비용: 토큰 1개 추가. 틀릴 가능성 없음.

```

### 4.
```
Ruling: **hex 값을 유지하고 테스트 지표를 바꾼다.** WCAG 명암비는 어두운 면끼리
  비교할 수 없다 — 공식의 +0.05 항이 저휘도를 지배해 모든 다크 ladder 가 1.0~1.15 로
  압축된다(GitHub dark 1.094, Linear 1.073, 본 ladder 1.082 → 구분 불가).
  올바른 지표는 휘도 배율이고 본 ladder 는 2.56x / 1.67x / 1.67x 로 GitHub(1.95x)·
  Linear(1.77x) 보다 낫다. 임계값 1.5x 로 교체하고, surface3 < textSecondary 휘도
  단조성 테스트를 추가했다. 사용자가 목업에서 승인한 색은 그대로 둔다.
  비용: 1.5x 가 일부 디스플레이에서 불충분하면 surface 를 밝혀야 한다 — 토큰만 바뀌는
  변경이고 화면 코드 영향 없음.
  반영: 계획 Task 1 테스트 + spec §4.1(휘도 표 + WCAG 사용 금지 근거) + brief 재생성.
```

### 5.
```
Ruling: 구현자가 지적한 메달 테스트 결함이 맞다. "금>은>동 명도 순서" 라는 이름과
  달리 본문은 3:1 만 검사했고, 실제로 금(L 0.50537)과 은(L 0.50142)은 0.8% 차이로
  명도로 구분되지 않는다(순서는 성립하나 값이 조금만 바뀌어도 뒤집힌다).
  → 이름을 본문에 맞게 바꾸고, 셋을 구분하는 실제 근거인 "금·동은 따뜻한 유채색
  (hue<60), 은은 무채색" + "금/동 휘도 1.5배 이상"으로 테스트를 교체했다.
  비용: 메달 색을 나중에 바꿀 때 명도 순서가 아니라 유채/무채 성질을 지켜야 한다.
  반영: 계획 Task 2 테스트 + brief 재생성. 구현자 재개로 적용.
```

### 6.
```
Ruling: **테스트 파일은 Color 리터럴 금지 규칙에서 제외한다.** 금지값 테스트(Material
  2014 팔레트, 구 메달값)는 리터럴 없이 작성할 수 없고, teamColors 값 고정도 리터럴이
  본질이다. Task 14 가드의 scanRoots 는 lib/core/{widgets,theme} 뿐이라 충돌 없다.
  이 판정은 남은 12개 Task 전부에 적용되므로 각 dispatch 에 명시한다.
  비용: 없음 — 테스트는 배포물이 아니고 가드가 감시하지 않는다.

```

### 7.
```
Ruling: **Pretendard 정적 4 weight(총 10MB)를 그대로 채택한다.** PretendardStd(약 1MB/weight)
  는 KS X 1001 범위 밖 글자를 빼므로 사용자 닉네임·지역명·캡션 같은 UGC 에서 두부(tofu)
  가 날 수 있다. 또 w400(Regular)은 AppTextStyles 어느 토큰도 쓰지 않지만, 앱 전역에
  weight 미지정 TextStyle 이 많아 빼면 그 텍스트가 w500 으로 굵어지는 시각 회귀가
  Phase 3~6 에 번진다. 4 weight 유지.
  비용: 앱 설치 용량 +10MB. 한국어 앱의 통상 비용이고 런타임 비용은 없다.
```

### 8.
```
Ruling: **구현자의 FontWeight.index → .value 편차를 승인하고 계획에 반영한다.**
  확인 결과 .index 는 Flutter 3.41 에서 deprecated("Use value, which is more precise")
  이고 두 값 모두 단조이므로 w700 상한 비교의 의미가 동일하다. 계획 Task 3·5 의 3곳을
  .value 로 통일(커밋 반영). 구현자 편차가 계획보다 옳았다.
  비용: 없음.
```

### 9.
```
Ruling: **커밋 트레일러는 브랜치 전체에서 "Claude Opus 5" 로 통일한다.** 구현자(haiku)가
  자기 하네스 리마인더에 "Claude Haiku 5.5" 가 적혀 있다고 질문했다. 엄밀히는 각
  커밋을 만든 모델이 다르므로 혼재가 더 정확하지만, 한 브랜치에 모델명 4개가 섞이면
  읽는 사람에게 노이즈이고, 이 작업은 컨트롤러 세션의 계획을 대행 실행한 것이다.
  비용: 커밋 메타데이터가 조정 모델명을 가리킨다(실행 모델명이 아님). 사용자 저장소
  메타데이터라 최종 보고에서 명시해 사용자가 바꿀 수 있게 한다.
```

### 10.
```
Ruling: **리뷰어의 "새 deprecated info 발생" 예측은 틀렸고, 더 중요한 사실이 드러났다.**
  analyze 는 여전히 20건이고 deprecated_member_use_from_same_package 가 0건이다.
  이 규칙은 Dart 기본 진단이 아니라 린트이고 flutter_lints 에 없다. 실측: lib/features
  에 구 토큰 참조 72건, analyze 경고 0건. spec 이 "@Deprecated 로 남겨 Phase 6 에서
  제거"를 컴파일러 도움 전제로 썼는데 사실이 아니었다.
  → Phase 6 선행 조건으로 해당 린트 활성화를 spec 에 명시(커밋 035ad75). Phase 1~5
  에서는 켜지 않는다 — 72건+ info 가 모든 Task 의 analyze 검증을 가리는데 그 구간은
  features 를 마이그레이션하지 않아 아무 값도 못 산다. 그 구간 신호는 grep 게이트다.
  비용: Phase 6 까지 폐기 토큰 사용이 컴파일러로 안 잡힌다. grep 게이트가 대신한다.
```

### 11.
```
Ruling: **Task 5 Step 8(시각 검증)을 구현자에게서 회수해 컨트롤러가 수행한다.**
  구현자는 화면을 볼 수 없으므로 "눈으로 7가지 확인" 을 시킬 수 없고, 수행하지 않은
  검증을 보고하게 만드는 것이 더 나쁘다. 구현자에게는 대신
  `flutter build ios --simulator --debug` 빌드 검증을 지시했다(테스트가 아니라 실제
  앱 바이너리로 컴파일되는지 증명). 시각 검증은 Task 5 리뷰 통과 후 컨트롤러가 하고,
  못 하면 "하지 않았다" 고 보고한다 — 했다고 주장하지 않는다.
  비용: 시각 회귀가 Task 5 리뷰까지 안 잡힌다. Phase 1 전체의 payoff 지점이라
  반드시 수행한다.
```

### 12.
```
Ruling: **구현자의 elevatedButtonTheme 변경을 승인하고 계획을 고쳤다.** brief 는 그대로
  두라고 했으나 fontSize: 16 리터럴이 Task 14 가드를 위반하므로 그대로 두면 반드시
  되돌아와야 했다. 영향 범위 실측: lib/features 의 ElevatedButton 7곳 중 3곳이 인라인
  styleFrom 으로 테마를 덮어쓰므로 변경이 닿는 곳은 league_create_screen:459 한 곳.
  비용: 그 한 곳의 버튼 라벨 16→15px, radius 12→14. 의도된 방향과 일치.
  반영: 계획 Task 5 Step 5 주석 갱신(커밋 반영).
```

### 13.
```
Ruling: **라이트 테마 input fill 의 Color(0xFFF3F4F6) → AppColors.lightDivider 치환을
  수용한다.** 리터럴 제거는 필수였고 라이트는 Phase 7 까지 도달 불가 코드다. 다만
  divider 토큰을 surface fill 로 쓰는 것은 의미상 냄새다 — Phase 7 에서 라이트가
  자체 surface ladder 를 갖거나 삭제될 때 정리한다.
  비용: Phase 7 까지 라이트 입력 필드가 의도보다 약간 어둡다(도달 불가 코드).
```

### 14.
```
Ruling: **리뷰어가 Minor 로 올린 labelLarge 매핑을 실질 결함으로 승격해 수정 지시.**
  리뷰어는 grep 실패로 영향 범위를 못 재고 "시각 검증에서 보라" 고 넘겼다. 실측하니
  labelLarge 를 읽는 위젯이 lib/features 에 49곳(TextButton 37 · OutlinedButton 10 ·
  FilledButton 2)이다. bodySm(13 w500)으로 두면 Material 기본(14 w600)보다 작고
  가벼워져 49개 버튼이 전보다 약해진다 — 계획의 전제(글자를 키워 위계를 만든다)와
  정반대이고 Phase 3~6 동안 계속 약하게 보인다.
  → AppButton 의 라벨 스타일과 동일하게 body(15) w700 으로 바꾸고 테스트로 고정.
  비용: 49곳 버튼 라벨이 14→15px, w600→w700. 의도된 방향.
  반영: 계획 _textTheme 갱신 + brief 재생성 + 구현자 재개(fix round 1).
```

### 15.
```
Ruling: **surface 면 구분이 스와치에서 약하다는 관찰을 조정 없이 진행한다.** 사용자가
  "계속 진행해" 로 응답했고, 조정이 필요하면 토큰 한 줄(surface1 #141417 → #1A1A1E)
  이라 Phase 어디에서든 즉시 반영된다. 지금 멈춰 색을 바꾸면 Task 6~14 의 기준선만
  흔들린다. 최종 보고에서 사용자 확인 항목으로 올린다.
  비용: 면 구분이 실제로 약하면 Phase 3~6 작업분을 눈으로 다시 봐야 한다. 단 토큰
  변경이라 코드 재작업은 없다.

```

### 16.
```
Ruling: **구현자의 getMaxScaleOnAxis → storage[0] 교체를 승인하고 계획을 고쳤다.**
  직접 검증: Matrix4.diagonal3Values(0.98, 0.98, 1.0) 에서 getMaxScaleOnAxis() 는
  1.0 을 반환한다(z 축이 최대). 즉 내 '축소된다' 테스트는 영원히 실패할 수 없었고
  '복귀한다'/'비활성은 변하지 않는다' 두 개는 vacuous 였다. storage[0](x 축 배율)이
  올바른 probe 다. 구현자가 pump(60ms) 를 추가하고 복귀 테스트가 먼저 1.0 미만으로
  내려갔음을 확인하도록 바꾼 것도 타당하다.
  비용: 없음 — 테스트가 비로소 실제 동작을 검증하게 됐다.
  반영: 계획 Task 6 테스트 3곳 수정 + 주석으로 이유 기록(커밋). Task 7~10 이 복사할
  패턴이므로 리뷰어에게 harness 적합성 판단을 명시적으로 요청했다.
```

### 17.
```
Ruling: 넷 다 수정 지시. 리뷰어 제안 중 Semantics 추가는 **보류** — Task 8
  AppIconButton 이 자체 Semantics 를 감싸므로 버튼 역할이 중첩된다. 배치는 Task 8
  에서 결정한다. 비활성 탭 삼킴(HitTestBehavior.opaque)은 의도로 확정, doc 한 줄 추가.
  비용: 90ms 최소 노출이 연속 탭에서 약간 늦게 느껴질 수 있다. 조정은 상수 한 줄.
```

### 18.
```
Ruling: **구현자 편차 2건 승인 + 계획 반영.** 둘 다 실측 확인했다.
  (1) 균일 vertical padding 8 이면 sm 이 34.8px(bodySm 13×1.45≈18.8 + 16) 로 렌더돼
      계획 자신의 '높이 32' 테스트가 실패한다. sm 만 4 로 낮춘다.
  (2) 테스트 harness 의 SizedBox(width:) 가 자식에게 **타이트** 폭을 준다. 버튼이
      fullWidth 와 무관하게 그 폭을 채우므로 "기본값은 전체폭이 아니다" 테스트가
      통과할 수 없었다. ConstrainedBox(maxWidth:) 로 바꾸고 타이트 제약은 별도 테스트.
  비용: 없음 — 둘 다 계획이 틀렸던 것.
```

### 19.
```
Ruling: **Important 1(로딩이 비활성처럼 보임)은 수정한다.** AppTappable(enabled:
  !loading) 이 disabledOpacity 0.45 를 적용해 로딩 버튼이 꺼진 것처럼 보인다. 구
  AppButton 은 의도적으로 loading 을 페이드에서 제외했었다(fade = disabled &&
  !loading). 비활성("못 쓴다")과 로딩("작업 중")은 다른 상태이고 전자만 페이드해야
  한다. AppTappable 이 disabledOpacity 를 이미 노출하므로 Task 6 수정 없이
  `disabledOpacity: loading ? 1.0 : 0.45` 로 해결. Task 8~10 이 이 패턴을 복사하므로
  여기서 확정한다. 비용: 없음.
```

### 20.
```
Ruling: **Important 2(sm 의 32px 탭 타깃)는 문서화로 처리하고 코드는 두 . AppTappable
  의 minHitSize 는 레이아웃 제약이라 올리면 버튼이 커져 32px 디자인이 무너진다.
  히트테스트 전용 확장은 Task 6 위젯 변경이라 지금 재개할 가치가 없다. sm 은 주변
  여백이 있는 인라인 용도로 한정하고 단독 주 타깃으로 쓰지 않는다 —
  DESIGN_SYSTEM.md(Task 14)에 기록.
  비용: sm 버튼이 44pt 권장치 미달. 호출부 규율에 의존한다.
```

### 21.
```
Ruling: **라이트 테마 회귀는 Phase 7 로 이연.** 구 AppButton 은 context.isDark 로
  분기했으나 신규는 다크 토큰 고정이다. 확인: main.dart:190 이 themeMode:
  ThemeMode.dark 고정이라 도달 불가 코드. Phase 7 에서 라이트 존폐를 정할 때 함께 처리.
```

### 22.
```
Ruling: **finding 3 은 내 요구사항이 불가능했던 것이므로 닫는다.** "onPressed: null
  버튼에 탭해도 증가하지 않는 카운터를 붙여라" 고 지시했으나, onPressed 가 null 이면
  호출될 콜백 자체가 없으므로 expect(taps, 0) 은 어떤 구현에서도 실패할 수 없다 —
  내가 논리적으로 불가능한 테스트를 요구했다. 재리뷰어 지적이 정확하다.
  '비활성 버튼이 탭을 무시한다' 를 의미 있게 검증할 수 있는 경우는 콜백이 존재하는
  loading: true + non-null onPressed 뿐이고, 그 테스트는 이미 실재하며 진짜다.
  onPressed: null 에 대해서는 0.45 페이드 assert 가 올바른 검증이고 그건 수정됐다.
  비용: 없음. 단 아래 minor 가 남는다.
```

### 23.
```
Ruling: **구현자 편차 2건 승인 + 계획 반영.**
  (1) Align(widthFactor:1, heightFactor:1) 로 AppTappable 을 감쌌다. 없으면 타이트한
      부모(100x100)가 버튼 면을 늘려 40x40 정사각이 깨진다. Center 로 바꾸면 테스트가
      실패함을 구현자가 확인. Task 6·7 에서 반복된 제약 문제와 같은 계열이다.
  (2) BorderRadius.circular(token) → AppRadius.brMd/brSm. const 이고 제약에 더 정확.
  비용: 없음.
```

### 24.
```
Ruling: **비활성 tap 액션 결함을 AppTappable 에서 고친다(Task 6 재개).** 구현자와
  리뷰어가 독립 지적했고 컨트롤러가 실측 확인:
    DISABLED: hasTapAction=true  isEnabled=false
    ENABLED:  hasTapAction=true
  즉 비활성 버튼이 보조기기에 "비활성"이라 표시하면서 "탭 가능"하다고 광고한다.
  원인: GestureDetector 가 onTapDown/Up/Cancel 을 무조건 등록해 TapGestureRecognizer
  가 존재하고, Flutter 는 recognizer 유무로 semantic tap 액션을 파생한다.
  → 세 핸들러를 _enabled 로 게이트. onTap/onLongPress 는 이미 게이트돼 있으므로
  비활성 시 recognizer 가 하나도 없게 된다.
  **미확인 전제**: HitTestBehavior.opaque 가 콜백 없이도 탭을 삼키는지. 내 예상은
  "삼킨다" 이나 확인 안 됐으므로 구현자에게 증명 테스트를 요구하고, 아니면 BLOCKED
  보고하도록 지시했다(그 경우 삼킴 동작과 semantics 수정이 진짜 충돌이므로 내가 판단).
  비용: Task 6 을 다시 연다. Task 9·10 이 상속하기 전이라 지금이 가장 싸다.
```

### 25.
```
Ruling: **구현자 편차 승인 + 계획 반영 — 계획의 네 번째 제약 버그.**
  brief 의 Row + Expanded 는 느슨한 폭에서도 가용 폭을 전부 차지하므로 Center 안의
  카드가 내용에 맞춰 줄어들지 못한다. Stack(fit: StackFit.passthrough) + Positioned
  edge + Padding(left: _edgeWidth) 로 교체. 타이트는 그대로 넘기고 느슨하면 본문
  크기를 따른다. 구현자가 plain/accentEdge/onTap 세 경우를 타이트·느슨 양쪽 테스트.
  비용: 없음.
  누적: Task 6(Stack 기본 loose) · 7(SizedBox 가 타이트 폭) · 8(타이트 부모가 버튼 면
  확장) · 9(Row+Expanded) — Flutter 제약 전파가 이 디자인 시스템의 반복 함정이다.
  Task 10(AppListRow/Group) dispatch 에도 같은 강도로 전달할 것.
```

### 26.
```
Ruling: **Important(tintColor 무시 테스트가 tinted 경우를 못 잡음)을 조사하다
  더 나은 판정에 도달했다 — tintColor 를 무시하지 말고 선 색으로 이어받는다.**
  호출부 실측: tinted 7곳의 tintColor = gold 4 · accent 2 · warning 1, danger 0.
  리뷰어가 걱정한 "빨간 배너가 초록 선" 은 존재하지 않지만, **1위 강조 카드 4곳이
  금색에서 초록으로** 바뀌고 Phase 3~6 내내 그 상태로 남는다. 아무 이득 없는 회귀다.
  → `return edgeColor ?? tintColor ?? AppColors.accent;` (deprecated tinted 경로에만).
  accentEdge 는 tintColor 를 읽지 않는다. tintAlpha 는 배경 불투명도용이라 계속 무시.
  비용: @Deprecated 파라미터 하나가 더 이상 완전 inert 가 아니다. 다만 "구 의도를
  새 표현으로 옮기는 다리" 라는 점에서 다른 별칭들과 철학이 같다.
```

### 27.
```
Ruling: **4건 전부 승인 + 계획 반영.**
  (1) hairline 마다 같은 const Key → 같은 부모 형제에 중복 Key 는 금지라 3행
      이상이면 "Duplicate keys found" 예외. 계획 자신의 '3행이면 hairline 2개'
      테스트가 터졌을 것이다. Key 를 한 겹 안쪽 SizedBox 로 이동.
  (2) Row + Expanded 가 느슨한 폭을 전부 차지(Task 9 와 같은 계열) →
      mainAxisSize.min + spaceBetween + Flexible. 구현자가 Flexible→Expanded 로
      되돌리면 3개 테스트가 실패함을 확인.
  (3) 그룹이 느슨한 폭에서 hairline 을 화면 전체로 펼침 → IntrinsicWidth +
      stretch Column. 비용: 레이아웃 패스 1회 추가. 설정 그룹엔 무해, 긴 리스트엔
      쓰지 말 것(구현자가 명시).
  (4) brief 의 'danger 배경이 중성이다' 테스트가 vacuous — 행에 DecoratedBox 가
      아예 없어 루프가 0회 돌았다. DecoratedBox/ColoredBox/Ink 부재를 직접 assert
      하도록 교체.
  누적 제약 결함 5건(Task 6·7·8·9·10). 누적 vacuous 테스트 결함 4건.
```

### 28.
```
Ruling: **리뷰어가 "추론이니 한 번 실행해 확인하라" 고 남긴 리스크를 컨트롤러가
  실측해 닫았다.** IntrinsicWidth 는 자식이 intrinsic 사이징을 지원해야 하는데,
  탭 가능한 행을 그룹에 넣는 조합(= Phase 5 의 실제 모양)이 테스트되지 않았다.
  실측: 탭 가능 행 3개 + 긴 danger subtitle 을 Center 안 AppListGroup 에 넣어
  렌더 → 예외 없음, 469.3 x 188.0, 탭 동작 정상.
  비용: 없음. Minor 로 남은 커버리지 공백은 최종 리뷰로 넘긴다.
```

### 29.
```
Ruling: **구현자가 내 테스트를 mutation 테스트해 약점을 찾았다 — 승인한다.**
  brief 의 '오버플로 없음' 테스트는 FittedBox 를 BoxFit.none 으로 바꿔도 통과했다.
  구현자가 "축소된 값·단위 rect 가 블록 안에 있다" 를 직접 assert 하는 테스트를 추가
  했고 그건 해당 mutation 에서 실패한다. 내가 요구한 규율을 스스로 적용한 사례다.
```

### 30.
```
Ruling: **계획의 낡은 서술 2건 정정.** (1) secondary 라벨을 12px(격차 8)로 적었으나
  12px 토큰은 Task 3 에서 폐기됐다 — 코드는 label(10), 실제 격차 10. 구현자가 코드를
  따른 것이 옳다. (2) 테스트 이름 "단위는 ellipsis 된다" 가 본문(라벨 검사)과 불일치
  — Task 2 메달 테스트와 같은 종류. 계획 이름을 본문에 맞췄고, 테스트 파일에 낡은
  이름이 남아 있으면 리뷰어가 Minor 로 잡도록 지시.
```

### 31.
```
Ruling: **Minor 3건을 Task 14 로 이월한다(별도 fix round 를 돌리지 않는다).**
  대상: (1) 테스트 이름 "단위는 ellipsis 된다" → "라벨은 ellipsis 된다",
  (4) StatBlock doc 이 StatBox/StatNumber 를 대체 대상으로 명시하지 않고
      spaceEvenly/Spacer/GridView 로 균등분할을 재현할 수 있다는 경고가 없음,
  (7) StatusDot 라벨 Text 에 maxLines/overflow 가 없어 긴 상태 문자열이 좁은 Row
      에서 넘칠 수 있음.
  근거: 셋 다 문서·문자열 수준이고 Task 14 가 DESIGN_SYSTEM.md 와 카탈로그를
  어차피 건드린다. 문서 문구 때문에 fix 라운드 + 재리뷰 2개 에이전트를 쓰는 것은
  낭비다. 비용: Task 14 가 누락하면 이 세 건이 최종 리뷰까지 남는다.
```

### 32.
```
Ruling: **구현자 편차 2건 승인 + 계획 반영 — 제약 결함 6·7번째.**
  (1) AppSectionHeader 가 Row+Expanded 라 느슨한 폭을 전부 차지 → mainAxisSize.min
      + spaceBetween + Flexible (Task 9·10 과 같은 계열).
  (2) DangerZone 이 Column(start) 라 타이트 폭에서 그룹이 쪼그라듦. 그냥 stretch 면
      느슨한 폭에서 화면 전체로 펼쳐짐 → IntrinsicWidth + stretch Column
      (AppListGroup 과 같은 해법).
  구현자가 각 수정을 되돌려 해당 느슨-폭 테스트가 실패함을 확인. 비용: 없음.
  **누적 제약 결함 7건(Task 6·7·8·9·10·12×2).** 계획 전반의 체계적 약점이다.
```

### 33.
```
Ruling: **구현자 편차 2건 승인 + 계획 반영.**
  (1) surfaceTintColor: Colors.transparent 추가(브리프 누락) — elevation 0 만으로는
      M3 가 스크롤 시 surface 를 틴트하는 것을 못 막는다.
  (2) preferredSize 테스트가 TabBar 를 TabBar 로 비교하는 순환 논증이었다. 고정 높이
      PreferredSize 로 산술을 고정 + 실제 TabBar 클리핑 여부는 별도 pump 테스트.
      실측: 빈 TabBar 와 2탭 TabBar 모두 48.0 이라 원래 테스트도 통과는 했다
      (틀려서가 아니라 반증 불가라서 교체).
```

### 34.
```
Ruling: **Task 13 Minor 5건을 최종 whole-branch 리뷰의 단일 fix 웨이브로 모은다.**
  지금 Task 14 구현자가 실행 중이고 구현 에이전트는 한 번에 하나만 띄운다.
  Minor 는 loop 에 넣지 않는 것이 원칙이며, 최종 리뷰가 어차피 fix 디스패치 1회를
  낸다 — 거기가 가장 싼 지점이다. 비용: 이 5건이 최종까지 남는다(전부 비차단).
```

### 35.
```
Ruling: **menu_item.dart 는 범위 밖이 아니었다 — 내 dispatch 파일 목록이 틀렸다.**
  brief Step 3(spec §5.1)에 AppMenuItem→AppTappable 전환이 명시돼 있었다. 구현자가
  brief 를 따르고 불일치를 보고한 것이 옳다. empty_state/app_text_field 의 fontSize
  치환도 brief 의 "기계적이고 국소적이면 고쳐라" 에 해당한다.
```

### 36.
```
Ruling: **DESIGN_SYSTEM.md §9.8 제약 섹션을 컨트롤러가 ledger 와 대조 검증 — 7행 전부
  정확하다.** 구현자가 내 요약만으로 재구성했는데 실제 사건·원인·해법이 맞다.
  테스트 하니스 예시(tight/loose 두 벌)와 "위젯은 자기가 어느 제약을 받을지 모른다"
  원칙은 내가 썼을 것보다 낫다. 수정 불필요.
```

### 37.
```
Ruling: **Important 2건 수정 지시. 둘 다 가드 자신의 구멍이고, 가드는 Phase 3~6 을
  지키는 물건이라 여기서 끝낸다.**
  (1) 전 규칙 일괄 면제 → 파일별·규칙별 래칫(Map<String, Map<String,int>>).
      리뷰어가 면제 파일들을 내 regex 로 직접 grep 해 대부분 1~3개 규칙만 위반함을
      보였다 — 일괄 면제는 이미 통과하는 규칙까지 눈을 감긴다. 카운트 **정확 일치**로
      assert 해 초과는 새 위반으로, 미달은 "숫자를 낮춰라" 로 실패시킨다(고치면
      래칫이 조여지고 슬랙이 회귀를 재흡수하지 못한다). 래칫 키의 파일 실재도 assert.
  (2) dartFiles() 의 `if (!dir.existsSync()) continue;` 때문에 scanRoots 오타 시
      0개 파일을 스캔하고 전 규칙이 통과한다 — Task 10 의 0회 루프와 같은 실패 형태.
      expect(dartFiles(scanRoots), isNotEmpty) 추가.
  동반 수정: (3) 규칙 self-test(심은 위반 증명을 영구화 — 수동 증명은 삭제됐다),
  (4) 아이콘 크기 규칙 신설(내 제약인데 미집행 — menu_item:56 size:22,
      empty_state:33 size:36 이 그래서 살아남았다), (5) menu_item:55 의 destructive
      showIcon 이 아이콘과 텍스트를 **둘 다** 빨갛게 칠해 이 Task 가 방금 쓴 §9.7
      ("아이콘과 텍스트 동시" 금지)을 위반한다.
  범위 제외: 멀티라인 regex 회피, 누락된 버튼 타입, FontWeight.index 가드 — Phase 3
  에서 lib/features 로 범위를 넓힐 때 함께.
```


## 이연된 Minor


1. Task 1: minor (deferred): 테스트가 Color(0xFFFFFFFF) 리터럴 사용 + onDanger 미검증 → AppColors.onDanger 로 바꾸고 dangerSolid 대비 4.5 이상 assert 추가 권장.
2. Task 1: minor (deferred): neonGreen/neonGreenDim/liveRed 별칭의 가리킴이 미검증 (3줄 expect).
3. Task 1: minor (deferred): app_colors.dart textTertiary doc 의 수치 4.28/3.99 → 실제 4.33/4.00.
4. Task 1: minor (deferred): app_colors_test.dart:229 빈 줄 2개.
5. Task 2: minor (deferred): _hue 무채색 임계값 0.05 에 은(chroma 0.0471)이 너무 붙어 있다. 1바이트 변경으로 뒤집힌다. 0.08 로 올리면 무채색 최대 0.0471 과 유채색 최소 0.3451 사이에서 양쪽 1.7배/4.3배 마진을 얻는다. Minor 라 loop 에 넣지 않고 최종 리뷰에 넘긴다.
6. Task 2: minor (deferred): tierAngler(#6FA8C7) 가 info(#6FA8C7) 와 바이트 동일. 둘은 의미상 독립인데 값이 같아, 누가 "중복"으로 보고 별칭으로 묶을 위험이 있다. 최종 리뷰에서 한쪽 값 변경 또는 독립성 doc 명시를 판단.
7. Task 2: minor (deferred): app_colors.dart 티어 블록 주석 "명도·채도를 맞춰" 가 부정확 — 루키는 의도적으로 채도가 훨씬 낮고 테스트가 그에 의존한다.
8. Task 2: minor (deferred): 테스트 파일 Color 리터럴 (위 Ruling 으로 허용됨, 기록만).
9. Task 3: minor (deferred): '폐기 토큰에도 12px 이 없다' 테스트가 거의 vacuous — 네 별칭의 fontSize != 12 만 검사하고 그 값들은 이미 identity 테스트가 고정한다. 11개 전체를 순회해 "허용된 7개 값 중 하나"를 검사하거나 삭제 권장.
10. Task 3: minor (deferred): heading1~4 별칭에 identity assert 가 없다 — heading2 를 h3 에서 h2 로 바꿔도 아무 테스트가 못 잡는다. expect(heading2, h3) 류 4줄 추가 권장.
11. Task 3: minor (deferred): '제목은 w600 이상' 테스트 이름이 하한을 주장하나 본문은 정확 일치를 검사(이름만 부정확).
12. Task 3: minor (deferred): 테스트가 deprecated 멤버를 쓴다 — 별칭 메커니즘상 의도된 것.
13. Task 4: minor (deferred): app_radius_test.dart:148-152 '버튼 3사이즈 radius' 테스트가 vacuous — 앞 테스트가 all 을 정확 고정하므로 독립적으로 실패 불가. 삭제 또는 Task 7 (버튼)로 이동 권장.
14. Task 4: minor (deferred): app_radius_test.dart:175-179 '아이콘 44 미만' 도 any plausible value 통과 — 삭제 권장.
15. Task 4: minor (deferred): 오름차순 테스트가 정확-리스트 테스트와 중복.
16. Task 4: minor (deferred): stroke(1.6) 가 AppIconSize 안에 있어 "크기" 와 섞임 — all 이 크기만 담는다는 클래스 주석 권장.
17. Task 4: minor (deferred): 아이콘 테스트가 app_radius_test.dart 에 있음 — 분리가 깔끔.
18. Task 5: minor (deferred): 새 labelLarge 테스트가 darkTheme 만 검증 — 라이트만 따로 바꾸면 안 잡힌다(공유 헬퍼라 현재는 불가능).
19. Task 5: minor (deferred): 테스트 커버리지가 "테두리 없음" 주장보다 얇다 — 다크 카드와 다크 enabledBorder 만 고정. border/errorBorder/focusedErrorBorder, 라이트 카드·입력, chip/dialog/snackbar/elevatedButtonTheme 은 미고정. 일부 assert 는 구현을 되읽는 수준(colorScheme.primary == AppColors.accent).
20. Task 5: minor (deferred): AppSpacing.listRow 의 `vertical: lg + 1` 산술이 lg 변경 시 조용히 틀어진다(테스트가 13 을 고정해 방어됨).
21. Task 5: minor (deferred): AppElevation 구 별칭 sm/md 가 banner 를 반환해 기존 호출부 그림자가 바뀐다(sm 은 강해지고 md 는 약해짐). brief 대로이나 시각 검증 대상.
22. Task 6: minor (deferred): 90ms 윈도우 중 재누름 시 _pressedAt 이 갱신되지 않아 첫 탭의 지연 해제가 두 번째 누름의 시각 상태를 조기에 끈다. 90ms 내 더블탭 + 긴 두 번째 홀드에서만 발생, 시각 효과만 짧아짐. fix 는 press generation 카운터 또는 보류 중 해제 취소.
23. Task 7: minor (deferred): 그 테스트에 vacuous 한 expect(taps, 0) 줄이 남아 있다 (카운터를 증가시키는 것은 옆의 활성 버튼뿐). 오해를 부르므로 최종 리뷰에서 제거 판단.
24. Task 7: minor (deferred): _opacityOf 헬퍼가 ancestor/descendant 분기를 써서 브리프가 지정한 find.descendant(of: AppTappable) 직접 형태보다 읽기 어렵다. 동작은 맞다(AppTappable 이 스피너보다 먼저 자기 Opacity 를 만들므로 .first 가 정답).
25. Task 6: minor (deferred): enabled 이지만 onTap/onLongPress 가 둘 다 없는 AppTappable 은 이제 눌림 스케일이 안 나온다(이전엔 났다). 활성화할 대상이 없으므로 의도된 동작으로 보이나 고정하는 테스트는 없다.
26. Task 6: minor (deferred): semantics 테스트가 실패 경로에서 handle.dispose() 를 건너뛴다.
27. Task 9: minor (deferred): plain 테스트가 첫 DecoratedBox 만 보는 assert 를 아직 남겨둠(7-variant 루프가 이미 덮으므로 중복일 뿐 누락 아님).
28. Task 10: minor (deferred): 그룹 안에 탭 가능한 행 / 긴 텍스트 / 값 우측정렬을 검증하는 테스트가 없다(컨트롤러가 수동 확인했으나 회귀 방지는 안 됨).
29. Task 10: minor (deferred): 느슨한 hairline 테스트가 "그룹 폭 = 가장 넓은 행" 을 직접 주장하지 않고 간접 커버만 한다.
30. Task 10: minor (deferred): AppListGroup 의 ClipRRect 와 DecoratedBox radius 가 중복.
31. Task 11: minor (deferred): 테스트의 t.overflow isNot(ellipsis) 가 거의 항상 통과 (rect assert 가 실질 검증). 375pt 테스트가 tight-120 테스트와 중복. emphasis 매핑이 switch 3개로 분산(단일 레코드 테이블이 불변식을 한곳에 보임). 단위가 값의 베이스라인을 공유한다는 테스트가 없음(추론으로만 성립).
32. Task 12: minor (deferred): 빨강 부재 루프가 그룹의 DecoratedBox 만 잡는다. 행에 Container(color:)/ColoredBox 로 빨강이 들어가면 못 잡는다(현재 행은 DecoratedBox 를 안 쓰므로 실재하는 구멍은 아니나 회귀 방어가 없다). 행 수준 가드 권장.
33. Task 12: minor (deferred): 중첩 IntrinsicWidth(DangerZone + AppListGroup)가 긴 description + 느슨한 제약 조합에서 테스트되지 않음(추론상 maxWidth 로 clamp 되고 줄바꿈됨). 바깥 래퍼는 헤더와 그룹 폭을 맞추므로 중복이 아님.
34. Task 12: minor (deferred): 헤더 테스트가 textTertiary 를 assert 하지 않음. 제목 w600 를 assert 하는 테스트 없음. 테스트 파일에 dart format 위반 3건.
35. Task 13: minor (deferred → 최종): titleWidget 이 h2 스타일을 못 받는다는 doc 경고 없음 (Phase 3 마이그레이터가 title→titleWidget 바꾸면 Material 기본 스타일이 됨).
36. Task 13: minor (deferred → 최종): surfaceTintColor 가 어떤 테스트로도 고정되지 않음 — 제거해도 통과한다. Material.surfaceTintColor 를 assert 해야 한다. 내가 승인한 편차인데 그 편차를 지키는 테스트가 없다.
37. Task 13: minor (deferred → 최종): ellipsis 가 속성 재진술로만 고정됨(800px 기본 폭에선 문자열이 줄바꿈되지 않아 동작 검증이 아님). 혼잡 테스트에 1줄 높이 assert 추가 필요.
38. Task 13: minor (deferred → 최종): leadingWidth 의 40 이 하드코딩 — AppIconButton.boxOf(md) 로 묶어야 버튼 크기 변경 시 드리프트가 없다.
39. Task 13: minor (deferred → 최종): automaticallyImplyLeading: false 가 drawer 햄버거도 막는다. 현재 무해하나 Phase 3 에서 drawer 화면은 별도 처리 필요 — doc 에 기록 권장.
40. Task 14: minor (deferred → 최종): empty_state 아이콘이 36 → AppIconSize.hero(48) 로 커졌다(72px 원 안). 로직 오류는 아니나 눈에 보이는 변화 — 사용자 확인 대상.
41. Task 14: minor (deferred → 최종): icon-size 규칙 `size:\s*[0-9]` 가 아이콘 아닌 size: 인자도 잡는다(현재 래칫이 맞아 무해).

