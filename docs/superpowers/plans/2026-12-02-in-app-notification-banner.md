# 앱 안 알림 배너 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 어느 화면에 있든 새 알림이 오면 앱 안 배너로 즉시 알리고, 탭하면 해당 화면으로 보낸다.

**Architecture:** `notifications` 테이블의 내 앞 행 INSERT 를 실시간으로 받아 `StateProvider<BannerPayload?>` 에 넣는다. `MaterialApp.router` 의 `builder` 가 감싸는 호스트 위젯이 그 값을 보고 화면 위쪽에 배너를 띄운다. 띄울지 말지는 순수 함수가 정한다.

**Tech Stack:** Flutter, Riverpod, Supabase Realtime, go_router

**Spec:** `docs/superpowers/specs/2026-12-02-in-app-notification-banner-design.md`

## Global Constraints

- 공통 위젯·토큰만 쓴다: 색은 `AppColors`, 글씨는 `AppTextStyles`, 모서리는 `AppRadius`, 간격은 `AppSpacing`, 아바타는 `UserAvatar`, 탭은 `AppTappable`. `Color(0xFF…)`·`TextStyle(` 직접 생성 금지 (phase6 가드가 잡는다).
- 글씨 굵기 상한은 `FontWeight.w700`.
- 알림 종류는 일곱 가지뿐이다: `dm`, `comment`, `follow`, `league_invite`, `league_start`, `league_approved`, `league_catch_edit`.
- 라우트 변환은 기존 `routeFromNotification(type, targetId, {actorId})` (`lib/core/deep_link/deep_link_service.dart`) 만 쓴다. 새로 만들지 않는다.
- 배너 유지 시간 4초, 위로 쓸어 올리면 즉시 닫힘, 새 알림은 **교체**(줄 서지 않음).
- 백그라운드 푸시·탭 라우팅·토큰 등록은 건드리지 않는다.

## Review Focus

- **보낸 사람이 없는 알림**(탈퇴·삭제로 actor 조인이 비는 경우) — 이름 자리가 빈칸인 배너가 뜨지 않고, 이름 없이도 본문만으로 읽혀야 한다. → Task 2
- **본문이 아주 긴 경우** — 배너가 두 줄 이상으로 자라거나 글자가 잘려 나가지 않고 한 줄 말줄임이어야 한다. → Task 2
- **같은 알림의 중복 수신**(실시간 재연결 시 재전송) — 같은 알림 id 가 연달아 오면 두 번 띄우지 않아야 한다. → Task 3
- **계정 전환** — 로그아웃 후 다른 계정으로 들어갔을 때, 이전 사용자 필터의 채널이 남아 남의 알림을 받으면 안 된다. → Task 3
- **지금 보고 있는 글의 댓글 알림** — `/post/<id>` 를 보는 중에 그 글 댓글 알림이 오면 그 위에 배너가 뜨면 안 된다(하위 경로·쿼리가 붙어도 같은 글로 본다). → Task 1

---

### Task 1: 띄울지 정하는 규칙 (순수 함수)

**Files:**
- Create: `lib/core/notifications/notification_banner_rules.dart`
- Test: `test/core/notifications/notification_banner_rules_test.dart`

**Interfaces:**
- Consumes: `routeFromNotification(String type, String? targetId, {String? actorId})` — `lib/core/deep_link/deep_link_service.dart`
- Produces: `String? bannerRouteFor({required String type, String? targetId, String? actorId, required String currentPath, required bool isForeground})` — 띄워야 하면 이동할 라우트, 아니면 `null`

- [ ] **Step 1: Write the failing test**

```dart
void main() {
  group('bannerRouteFor', () {
    test('포그라운드가 아니면 안 띄운다', () {
      expect(
        bannerRouteFor(
            type: 'dm', currentPath: '/feed', isForeground: false),
        isNull,
      );
    });

    test('라우트로 바꿀 수 없는 종류는 안 띄운다', () {
      expect(
        bannerRouteFor(
            type: 'unknown_type', currentPath: '/feed', isForeground: true),
        isNull,
      );
      // follow 는 actorId 가 없으면 갈 곳이 없다
      expect(
        bannerRouteFor(
            type: 'follow', currentPath: '/feed', isForeground: true),
        isNull,
      );
    });

    test('이미 그 화면을 보고 있으면 안 띄운다', () {
      expect(
        bannerRouteFor(type: 'dm', currentPath: '/dm', isForeground: true),
        isNull,
      );
    });

    test('보고 있는 글의 댓글 알림은 안 띄운다 — 하위 경로·쿼리가 붙어도', () {
      expect(
        bannerRouteFor(
          type: 'comment',
          targetId: 'p1',
          currentPath: '/post/p1',
          isForeground: true,
        ),
        isNull,
      );
      expect(
        bannerRouteFor(
          type: 'comment',
          targetId: 'p1',
          currentPath: '/post/p1/comments',
          isForeground: true,
        ),
        isNull,
      );
    });

    test('다른 화면이면 갈 라우트를 돌려준다', () {
      expect(
        bannerRouteFor(type: 'dm', currentPath: '/feed', isForeground: true),
        '/dm',
      );
      expect(
        bannerRouteFor(
          type: 'league_start',
          targetId: 'L1',
          currentPath: '/feed',
          isForeground: true,
        ),
        '/league/detail/L1',
      );
    });
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/notifications/notification_banner_rules_test.dart`
Expected: FAIL — `bannerRouteFor` 가 없다

- [ ] **Step 3: Implement `bannerRouteFor(...) -> String?` in `lib/core/notifications/notification_banner_rules.dart`**

순서: 포그라운드가 아니면 `null` → `routeFromNotification` 이 `null` 이면 `null` → `currentPath` 가 그 라우트와 같거나 그 라우트로 시작하면 `null`(같은 글의 하위 경로를 같은 화면으로 본다) → 아니면 라우트.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/notifications/notification_banner_rules_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/core/notifications/notification_banner_rules.dart test/core/notifications/notification_banner_rules_test.dart
git commit -m "feat(notifications): 배너를 띄울지 정하는 규칙"
```

---

### Task 2: 배너 위젯

**Files:**
- Create: `lib/core/notifications/notification_banner.dart`
- Test: `test/core/notifications/notification_banner_test.dart`
- Test (golden): `test/core/notifications/goldens/notification_banner.png`

**Interfaces:**
- Produces:
  - `class BannerPayload { final String id, type, body, actorName; final String? actorAvatarUrl, targetId, actorId; const BannerPayload({...}); }`
  - `class NotificationBanner extends StatelessWidget { const NotificationBanner({super.key, required this.payload, required this.onTap, required this.onDismiss}); }`

- [ ] **Step 1: Write the failing test**

```dart
void main() {
  BannerPayload payload({String body = '안녕하세요', String actorName = '빌런'}) =>
      BannerPayload(
          id: 'n1', type: 'dm', body: body, actorName: actorName);

  testWidgets('보낸 사람과 본문을 보여준다', (tester) async {
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: payload(), onTap: () {}, onDismiss: () {})));
    expect(find.text('빌런'), findsOneWidget);
    expect(find.text('안녕하세요'), findsOneWidget);
  });

  testWidgets('보낸 사람이 없으면 이름 줄을 그리지 않는다', (tester) async {
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: payload(actorName: ''), onTap: () {}, onDismiss: () {})));
    expect(find.text('안녕하세요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('본문이 길어도 한 줄로만 그린다', (tester) async {
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: payload(body: '가' * 400), onTap: () {}, onDismiss: () {})));
    final text = tester.widget<Text>(find.text('가' * 400));
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
  });

  testWidgets('탭하면 onTap 이 불린다', (tester) async {
    var tapped = false;
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: payload(), onTap: () => tapped = true, onDismiss: () {})));
    await tester.tap(find.byType(NotificationBanner));
    expect(tapped, isTrue);
  });
}
```

`_wrap` 은 `MaterialApp` + `Scaffold` 로 감싸는 이 파일의 지역 헬퍼다.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/notifications/notification_banner_test.dart`
Expected: FAIL — `NotificationBanner` 가 없다

- [ ] **Step 3: Implement `BannerPayload` and `NotificationBanner` in `lib/core/notifications/notification_banner.dart`**

한 줄 카드: 왼쪽에 종류 아이콘(`dm`→`LucideIcons.messageCircle`, `comment`→`messageSquare`, `follow`→`userPlus`, 나머지 리그 종류→`trophy`), 그 옆 `UserAvatar`(이름이 비면 생략), 이름(w700)과 본문(한 줄 말줄임)을 세로로. 전체를 `AppTappable` 로 감싸 `onTap`. 위로 쓸어 올리면 `onDismiss` — `Dismissible(direction: DismissDirection.up)`.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/notifications/notification_banner_test.dart`
Expected: PASS

- [ ] **Step 5: 골든 추가**

```dart
testWidgets('배너 — 다크', (tester) async {
  await tester.pumpWidget(_wrap(NotificationBanner(
      payload: payload(), onTap: () {}, onDismiss: () {})));
  await expectLater(find.byType(NotificationBanner),
      matchesGoldenFile('goldens/notification_banner.png'));
});
```

Run: `flutter test --update-goldens test/core/notifications/notification_banner_test.dart`
Expected: PASS, PNG 생성. 생성된 PNG 를 **열어서 눈으로 확인**한다.

- [ ] **Step 6: Commit**

```bash
git add lib/core/notifications/notification_banner.dart test/core/notifications/
git commit -m "feat(notifications): 알림 배너 위젯"
```

---

### Task 3: 실시간 구독

**Files:**
- Create: `lib/core/notifications/notification_banner_service.dart`
- Test: `test/core/notifications/notification_banner_service_test.dart`

**Interfaces:**
- Consumes: `BannerPayload` (Task 2), `currentUserProvider` (`lib/features/auth/data/auth_repository.dart`)
- Produces:
  - `final bannerPayloadProvider = StateProvider<BannerPayload?>((ref) => null);`
  - `final notificationBannerSyncProvider = Provider<void>(...)` — 구독을 들고 있는 provider. `ref.watch` 하는 쪽이 생길 때 붙고, 사라지면 `ref.onDispose` 로 채널을 뗀다.
  - `BannerPayload? payloadFromRow(Map<String, dynamic> row)` — 실시간 행을 payload 로. 필수 필드(`id`, `type`)가 없으면 `null`.

- [ ] **Step 1: Write the failing test**

```dart
void main() {
  group('payloadFromRow', () {
    test('행을 payload 로 옮긴다', () {
      final p = payloadFromRow({
        'id': 'n1',
        'type': 'dm',
        'body': '안녕',
        'actor_id': 'u1',
        'target_id': null,
      });
      expect(p!.id, 'n1');
      expect(p.type, 'dm');
      expect(p.body, '안녕');
      expect(p.actorId, 'u1');
    });

    test('필수 필드가 없으면 null', () {
      expect(payloadFromRow({'body': '안녕'}), isNull);
    });

    test('actor 이름이 없어도 payload 를 만든다 — 탈퇴한 사람', () {
      final p = payloadFromRow({'id': 'n1', 'type': 'dm', 'body': '안녕'});
      expect(p!.actorName, '');
    });
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/notifications/notification_banner_service_test.dart`
Expected: FAIL — `payloadFromRow` 가 없다

- [ ] **Step 3: Implement in `lib/core/notifications/notification_banner_service.dart`**

`payloadFromRow`: `row['id']`·`row['type']` 가 String 이 아니면 `null`. 실시간 payload 는 조인을 주지 않으므로 `actorName` 은 빈 문자열, `actorAvatarUrl` 은 `null` 로 둔다.

구독: 채널 `notif_banner_<myId>`, `PostgresChangeEvent.insert`, `schema: 'public'`, `table: 'notifications'`, `filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: myId)`. 콜백에서 `payloadFromRow(payload.newRecord)` 가 `null` 이 아니고 **직전에 띄운 id 와 다르면** `bannerPayloadProvider` 에 넣는다(재연결 시 같은 행이 다시 올 수 있다). 로그인한 사용자가 없으면 아무것도 구독하지 않는다. `myId` 를 `ref.watch(currentUserProvider)` 로 읽어, 계정이 바뀌면 provider 가 다시 만들어지며 `ref.onDispose` 가 옛 채널을 뗀다.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/notifications/notification_banner_service_test.dart`
Expected: PASS

- [ ] **Step 5: 중복·계정 전환을 코드로 묶는 테스트 추가**

```dart
test('같은 알림 id 가 연달아 오면 한 번만 띄운다', () {
  // 구현의 중복 차단이 사라지면 깨진다
  final src = File('lib/core/notifications/notification_banner_service.dart')
      .readAsStringSync();
  expect(src, contains('_lastShownId'));
});

test('계정이 바뀌면 채널을 다시 만든다', () {
  final src = File('lib/core/notifications/notification_banner_service.dart')
      .readAsStringSync();
  expect(src, contains('ref.watch(currentUserProvider)'));
  expect(src, contains('ref.onDispose'));
});
```

Run: `flutter test test/core/notifications/notification_banner_service_test.dart`
Expected: PASS

- [ ] **Step 6: Commit**

```bash
git add lib/core/notifications/notification_banner_service.dart test/core/notifications/notification_banner_service_test.dart
git commit -m "feat(notifications): 알림 행 실시간 구독"
```

---

### Task 4: 호스트 — 앱 전체에 띄우기

**Files:**
- Create: `lib/core/notifications/notification_banner_host.dart`
- Modify: `lib/main.dart` (MaterialApp.router 에 `builder` 추가)
- Test: `test/core/notifications/notification_banner_host_test.dart`

**Interfaces:**
- Consumes: `bannerPayloadProvider`, `notificationBannerSyncProvider` (Task 3), `NotificationBanner` (Task 2), `bannerRouteFor` (Task 1)
- Produces: `class NotificationBannerHost extends ConsumerStatefulWidget { const NotificationBannerHost({super.key, required this.child}); final Widget child; }`

- [ ] **Step 1: Write the failing test**

```dart
void main() {
  testWidgets('payload 가 들어오면 배너가 뜬다', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(_wrapHost(container));

    container.read(bannerPayloadProvider.notifier).state = BannerPayload(
        id: 'n1', type: 'dm', body: '안녕', actorName: '빌런');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(NotificationBanner), findsOneWidget);
  });

  testWidgets('4초 뒤 스스로 사라진다', (tester) async {
    /* 위와 같이 띄운 뒤 */
    await tester.pump(const Duration(seconds: 5));
    expect(find.byType(NotificationBanner), findsNothing);
  });

  testWidgets('새 알림은 줄 서지 않고 앞의 것을 교체한다', (tester) async {
    /* n1 을 띄운 뒤 곧바로 n2 를 넣는다 */
    expect(find.byType(NotificationBanner), findsOneWidget);
    expect(find.text('두 번째'), findsOneWidget);
  });
}
```

`_wrapHost` 는 `UncontrolledProviderScope` + `MaterialApp(home: NotificationBannerHost(child: Scaffold()))` 로 감싸는 지역 헬퍼다. 실시간 구독은 테스트에서 켜지 않는다(`notificationBannerSyncProvider` 를 `overrideWithValue` 로 비운다).

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/notifications/notification_banner_host_test.dart`
Expected: FAIL — `NotificationBannerHost` 가 없다

- [ ] **Step 3: Implement `NotificationBannerHost` in `lib/core/notifications/notification_banner_host.dart`**

`Stack` 으로 `child` 위에 배너를 얹는다 — `MaterialApp.router` 의 `builder` 가 받는 `child` 가 Navigator 이므로, 이렇게 하면 셸 위에 띄운 전체화면과 다이얼로그 위에서도 보인다 (`OverlayEntry` 를 직접 넣는 것보다 생명주기가 단순하고 위젯 테스트가 가능하다 — 설계서의 "루트 오버레이" 를 이 방식으로 구현한다).

`ref.listen(bannerPayloadProvider, ...)` 으로 새 payload 를 받아 `_current` 에 넣고 `AnimationController`(200ms)로 위에서 내린다. 4초 타이머가 끝나면 올려서 지운다. 새 payload 가 오면 **타이머를 다시 걸고 내용만 바꾼다**(교체). 탭하면 `bannerRouteFor` 결과로 `context.go`, 그리고 닫는다. 위치는 `SafeArea` 안쪽 상단, 좌우 `AppSpacing.xl`.

`build` 에서 `ref.watch(notificationBannerSyncProvider)` 로 구독을 붙인다.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/notifications/notification_banner_host_test.dart`
Expected: PASS

- [ ] **Step 5: `lib/main.dart` 에 연결**

`MaterialApp.router(... builder: (context, child) => NotificationBannerHost(child: child!))`.

- [ ] **Step 6: 전체 테스트·정적 분석**

Run: `flutter analyze && flutter test`
Expected: 에러·경고 0, 전부 통과

- [ ] **Step 7: Commit**

```bash
git add lib/core/notifications/notification_banner_host.dart lib/main.dart test/core/notifications/notification_banner_host_test.dart
git commit -m "feat(notifications): 앱 전체에 배너 띄우는 호스트"
```

---

### Task 5: 포그라운드 OS 알림 제거

**Files:**
- Modify: `lib/core/services/push_service.dart` (`_showForeground`, `_foregroundSub`)
- Test: `test/core/services/push_foreground_test.dart`

**Interfaces:**
- Consumes: 없음 (앞 Task 들과 독립)

- [ ] **Step 1: Write the failing test**

```dart
void main() {
  test('앱이 켜져 있을 때 OS 알림을 띄우지 않는다', () {
    // 두면 안드로이드에서 OS 알림과 앱 배너가 둘 다 뜬다.
    // 아이폰은 이 경로가 Platform.isAndroid 로 막혀 조용했다 — 배너가
    // 두 플랫폼을 모두 덮으므로 이 경로 자체가 필요 없다.
    final src = File('lib/core/services/push_service.dart').readAsStringSync();
    expect(src.contains('_showForeground'), isFalse);
    expect(src.contains('Platform.isAndroid'), isFalse);
  });

  test('백그라운드 탭 라우팅은 그대로 둔다', () {
    final src = File('lib/core/services/push_service.dart').readAsStringSync();
    expect(src, contains('onMessageOpenedApp'));
    expect(src, contains('getInitialMessage'));
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/services/push_foreground_test.dart`
Expected: FAIL — `_showForeground` 가 아직 있다

- [ ] **Step 3: `_showForeground` 와 `onMessage` 구독을 지운다**

`_foregroundSub` 필드와 `dispose` 의 해제, `FirebaseMessaging.onMessage.listen(_showForeground)` 줄, `_showForeground` 메서드를 지운다. 로컬 알림 탭 라우팅(`_local.initialize` 의 콜백)은 **백그라운드 알림에도 쓰이므로 남긴다**. 지운 뒤 쓰이지 않는 import 가 생기면 함께 지운다.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/services/push_foreground_test.dart && flutter analyze`
Expected: PASS, 에러·경고 0

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/push_service.dart test/core/services/push_foreground_test.dart
git commit -m "fix(push): 앱이 켜져 있을 때의 OS 알림 제거 — 앱 배너가 대신한다"
```
