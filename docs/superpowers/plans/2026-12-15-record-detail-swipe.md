# 내 기록 사진 화면 — 사진 크게 + 옆으로 넘기기 — 작업 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 내 기록 화면에서 사진을 자르지 않고 화면 폭 가득 보여 주고, 옆으로 밀어 앨범 순서대로 기록을 넘긴다.

**Architecture:** 화면 파일 하나(`personal_record_detail_screen.dart`)만 바꾼다.

- 기록 한 장의 본문(사진·길이 칸·거부 안내·장소 칸·시간)을 `_RecordPage` 로 옮긴다.
- 화면은 `PageView.builder` 로 그 쪽들을 넘긴다.
- 넘길 목록은 화면을 열 때 `myPersonalRecordsProvider` 값을 한 번 읽어 고정한다.
- 사진은 `_RecordPhoto` 가 그린다. 크기는 `recordPhotoSize` 로 정하고, 그림은 `BoxFit.contain` 으로 자르지 않는다.

**Tech Stack:** Flutter 3.41.9, flutter_riverpod 2.6, cached_network_image 3.4, flutter_map 7.0.2

**Spec:** `docs/superpowers/specs/2026-12-15-record-detail-swipe-design.md`

## Global Constraints

- **작업 폴더:** `/Users/jun/Desktop/code/HUK/fishing_competition_wt_record_swipe` (가지 `feat/record-detail-swipe`).
- **커밋:** 사용자가 말할 때만 한다. 계획에 커밋 단계는 없다.
- **바꾸는 파일:** `lib/features/my_league/presentation/screens/personal_record_detail_screen.dart` 와 새 테스트 `test/features/my_league/personal_record_detail_screen_test.dart` 뿐이다. 앨범·길 설정·공통 위젯은 건드리지 않는다.
- **새 코드 규칙:**
  - `Colors.*`·`Color(0x…)`·숫자 반경·숫자 아이콘 크기·`TextStyle(`·`GestureDetector`·Material 버튼을 쓰지 않는다.
  - `AppColors`·`AppTextStyles`·`AppSpacing`·`AppRadius`·`AppIconSize` 토큰만 쓴다.
  - 옮기기만 하는 기존 줄은 그대로 둔다. 화면 모양 지킴 테스트의 영역별 개수가 변하면 안 된다.
- **길이·장소·시간 칸:** 모양을 바꾸지 않는다. 옮기기만 한다.
- **글자:**
  - 제목은 `내 기록` 이다.
  - 몇 번째 표시는 `'${i + 1} / ${n}'` 이고, `n == 1` 이면 숨긴다.
- **사진 높이 상한:** 화면 높이(`MediaQuery.sizeOf(context).height`)의 2/3 이다.
- **모양 값이 없을 때 기본:** 3:4 (0.75) 다.

## Review Focus

1. **아이폰 왼쪽 끝 밀기:** 옆으로 넘기는 화면이 돼도 왼쪽 끝에서 밀면 앨범으로 돌아가야 한다 (Task 2 테스트 `아이폰에서 왼쪽 끝을 밀면 앨범으로 돌아간다`).
2. **메뉴 도중 넘기기:** 더보기 메뉴를 연 뒤의 동작은 메뉴를 연 순간 보고 있던 기록에 적용돼야 한다. 삭제가 다른 기록을 지우면 안 된다 (Task 2 테스트 `넘긴 뒤 삭제하면 보고 있던 기록을 지운다`).
3. **목록이 바뀌는 경우:** 보는 도중 보관함 사진이 올라가 목록이 바뀌어도 보고 있던 기록이 그대로여야 한다 (Task 2 테스트 `보는 도중 기록 목록이 바뀌어도 보고 있던 기록이 그대로다`).
4. **사진 모양:** 저장된 모양 값과 실제 사진 모양이 다르면 실제 사진 모양을 따라야 한다 (Task 1 테스트 `사진을 불러오면 실제 사진 모양으로 틀을 바꾼다`).
5. **사진을 못 불러올 때:** 틀은 저장된 값이나 3:4 로 남고, 그림 아이콘이 보인다. 오류로 화면이 깨지면 안 된다. 이건 모든 화면 테스트가 이미 겪는다 — 테스트에서는 인터넷 사진을 늘 못 불러온다.

---

### Task 1: 사진을 자르지 않고 크게

**Files:**
- Modify: `lib/features/my_league/presentation/screens/personal_record_detail_screen.dart`
- Test: `test/features/my_league/personal_record_detail_screen_test.dart` (새 파일)

**Interfaces:**
- Produces:
  - `Size recordPhotoSize({required double width, required double maxHeight, required double aspect})`. `aspect` 는 가로/세로다. 폭 가득일 때 높이가 상한 이하면 `Size(width, width / aspect)`, 넘으면 `Size(maxHeight * aspect, maxHeight)` 를 돌려준다.
  - 사진 상자의 키는 `ValueKey('record-photo-${post.id}')` 다.

- [ ] **Step 1: 테스트 작성**
  - `recordPhotoSize: 세로 3:4 는 폭 가득` — (430, 621, 0.75) → 폭 430, 높이 573.33(±0.01).
  - `recordPhotoSize: 아주 긴 사진은 높이 상한에서 멈추고 폭이 준다` — (430, 621, 0.5) → Size(310.5, 621).
  - `recordPhotoSize: 가로 4:3 은 폭 가득` — (430, 621, 4/3) → Size(430, 322.5).
  - `사진은 잘리지 않게 그린다` — 사진 상자 안 `CachedNetworkImage.fit == BoxFit.contain`.
  - `모양 값이 없으면 3:4 세로 틀로 잡는다` — 화면 430×932 → 사진 상자 크기 (430, 573.33).
  - `저장된 모양 값으로 틀을 잡는다` — `aspectRatio: 4/3` → (430, 322.5).
  - `사진을 불러오면 실제 사진 모양으로 틀을 바꾼다` — 저장 값 0.8, 이미지 캐시에 30×40 사진을 미리 넣는다(`CachedNetworkImageProvider(url)` 키) → 상자 (430, 573.33).
- [ ] **Step 2:** `flutter test test/features/my_league/personal_record_detail_screen_test.dart` → 실패한다(`recordPhotoSize` 가 없다).
- [ ] **Step 3: 구현**
  - `recordPhotoSize` 를 둔다.
  - `_RecordPhoto(post)` 는 StatefulWidget 이다.
    - 처음 모양은 `post.aspectRatio ?? 0.75` 다.
    - `CachedNetworkImageProvider(post.imageUrl)` 를 풀어서 `ImageStreamListener(onImage, onError: 무시)` 로 실제 가로/세로를 받으면 바꾼다. 위젯이 사라질 때 리스너를 뗀다.
  - 상자 구성:
    - 바깥은 `Center` + `SizedBox(key, size)` 다. 바탕은 `AppColors.bg` 다.
    - 안쪽은 `AppTappable` → 지금의 `FullscreenImageViewer.open(urls: [url])` 이다.
    - 그림은 `CachedNetworkImage(fit: BoxFit.contain)` 이다. 불러오는 중 표시와 오류 아이콘은 지금 것을 그대로 쓴다.
- [ ] **Step 4:** 같은 테스트, `test/features/phase6/`, `test/core/design_system_guard_test.dart` → 통과한다.

### Task 2: 옆으로 넘기기

**Files:**
- Modify: `lib/features/my_league/presentation/screens/personal_record_detail_screen.dart`
- Test: `test/features/my_league/personal_record_detail_screen_test.dart`

**Interfaces:**
- Consumes: Task 1 의 `_RecordPhoto`
- Produces (화면 안):
  - `List<Post> _records`, `int _index` 다.
  - `_RecordPage({required Post post})` 다.
  - 더보기 동작은 모두 `Post target` 인자를 받는다: `_delete(target)`, `_openEditSheet(target)`, `_downloadImage(target)`, `_shareToFeed(target)`.

- [ ] **Step 1: 테스트 작성** — 기록 A(51.0, 최신)·B(45.5)·C(38.0) 순서. 앨범 역할의 첫 화면에서 B 를 밀어 넣어(push) 연다.
  - `누른 기록에서 시작하고 제목 옆에 몇 번째인지 보인다` — `45.5`, `2 / 3`.
  - `왼쪽으로 밀면 더 예전, 오른쪽으로 밀면 더 최근 기록이다` — 왼쪽 밀기 → `38.0`·`3 / 3`. 오른쪽 두 번 → `51.0`·`1 / 3`.
  - `기록 목록이 없으면 그 한 장만 보이고 몇 번째 표시가 없다` — 공급자가 끝나지 않는다. `45.5` 만 보이고 `/` 표시가 없다. 왼쪽으로 밀어도 `45.5` 다.
  - `보는 도중 기록 목록이 바뀌어도 보고 있던 기록이 그대로다` — 연 뒤 목록 앞에 새 기록 N 이 끼어든다 → 여전히 `45.5`·`2 / 3`.
  - `넘긴 뒤 수정하기는 보고 있는 기록을 고친다` — 주인으로 로그인한다. 왼쪽 밀기 → 더보기 → `수정하기` → 장소 칸이 C 의 장소다.
  - `넘긴 뒤 삭제하면 보고 있던 기록을 지운다` — 가짜 `FeedRepository` 를 쓴다. 왼쪽 밀기 → 더보기 → `기록 삭제` → 밀어서 삭제 → `deletePost('c')` 가 한 번 불리고 첫 화면으로 돌아온다.
  - `지도 위에서 옆으로 밀어도 기록이 넘어간다` — A(좌표 없음)·B(좌표 있음) 두 개, B 를 연다. 지도 가운데에서 오른쪽으로 민다 → `1 / 2`.
  - `아이폰에서 왼쪽 끝을 밀면 앨범으로 돌아간다` — `TargetPlatform.iOS`. x=5 에서 오른쪽으로 끝까지 민다 → 첫 화면이 보인다.
- [ ] **Step 2:** 테스트 실행 → 실패한다(넘기기가 없다).
- [ ] **Step 3: 구현**
  - `initState`:
    - `ref.read(myPersonalRecordsProvider).valueOrNull` 을 읽는다.
    - 그 안에 `widget.post.id` 가 있으면 그 목록(복사본)을, 없으면 `[widget.post]` 를 쓴다.
    - `_index` 는 그 기록의 자리다. `PageController(initialPage: _index)` 로 시작하고, `dispose` 에서 정리한다.
  - **제목:**
    - `AppAppBar(titleWidget: Row[Text('내 기록', h2·textPrimary·한 줄), (n>1) Text('i / n', bodySm·w600·textSecondary)])` 다.
    - 간격은 `AppSpacing.md` 다.
  - **본문:** `PageView.builder(controller, itemCount: n, onPageChanged: setState(_index = i), itemBuilder: _RecordPage(post: _records[i]))` 다.
  - **더보기:**
    - 메뉴를 열 때 `final target = _records[_index]` 로 잡고, 모든 동작에 넘긴다.
    - 주인인지는 `target.userId` 로 본다.
  - **수정 저장:** `_records` 에서 `id` 가 같은 자리를 새 값으로 바꾼다(`setState`). 공급자 무효화는 지금 그대로 한다.
  - **삭제:** 지금 그대로 `deletePost(target.id)` 한 뒤 무효화하고 `Navigator.pop` 한다.
  - **지도:** `InteractionOptions(flags: InteractiveFlag.pinchZoom)` 다. 지도 테스트는 Step 3 의 넘기기 구현 뒤에 먼저 실패하는 것을 확인하고 바꾼다.
- [ ] **Step 4:** 같은 테스트, `test/features/phase6/`, `test/core/design_system_guard_test.dart`, `flutter analyze` 바뀐 파일 → 통과한다.
- [ ] **Step 5:** 전체 `flutter test` → 통과한다.
