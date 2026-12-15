import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;
import 'package:fishing_competition/core/widgets/slide_to_confirm.dart';
import 'package:fishing_competition/features/auth/data/auth_repository.dart';
import 'package:fishing_competition/features/feed/data/feed_repository.dart';
import 'package:fishing_competition/features/feed/data/post_model.dart';
import 'package:fishing_competition/features/my_league/presentation/screens/personal_record_detail_screen.dart';
import 'package:fishing_competition/features/profile/data/profile_repository.dart';

Post _post(
  String id, {
  double? length,
  double? aspectRatio,
  String? location,
  double? lat,
  double? lng,
}) =>
    Post(
      id: id,
      userId: 'u1',
      imageUrl: 'https://example.com/$id.jpg',
      aspectRatio: aspectRatio,
      length: length,
      location: location,
      lat: lat,
      lng: lng,
      isPersonalRecord: true,
      reviewStatus: 'approved',
      createdAt: DateTime(2026, 12, 4, 10, 59),
    );

/// 아이폰 15 Plus 화면(430×932).
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1290, 2796);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// 기록 화면을 바로 연다 (사진 크기만 볼 때).
Future<void> _openAlone(WidgetTester tester, Post post) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUserProvider.overrideWith((ref) => null),
      myPersonalRecordsProvider.overrideWith((ref) async => [post]),
    ],
    child: MaterialApp(home: PersonalRecordDetailScreen(post: post)),
  ));
  await tester.pump();
}

Finder _photoOf(String id) => find.byKey(ValueKey('record-photo-$id'));

User _user(String id) => User(
      id: id,
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: '2026-12-01T00:00:00Z',
    );

class _FakeFeed extends Fake implements FeedRepository {
  final deleted = <String>[];
  final edited = <String>[];

  @override
  Future<void> deletePost(String postId) async => deleted.add(postId);

  @override
  Future<void> updatePostMeta({
    required String postId,
    String? caption,
    String? location,
  }) async =>
      edited.add(postId);
}

/// 앨범 역할. 앨범처럼 기록 목록을 미리 불러 둔 채로 [open] 을 연다.
class _Album extends ConsumerWidget {
  const _Album({required this.open});
  final Post open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(myPersonalRecordsProvider);
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => PersonalRecordDetailScreen(post: open))),
          child: const Text('열기'),
        ),
      ),
    );
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _openFromAlbum(
  WidgetTester tester,
  Post open, {
  List<Post>? list,
  FutureOr<List<Post>> Function(MyPersonalRecordsRef ref)? records,
  User? user,
  FeedRepository? feed,
}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUserProvider.overrideWith((ref) => user),
      myPersonalRecordsProvider.overrideWith(records ?? (ref) async => list!),
      if (feed != null) feedRepositoryProvider.overrideWith((ref) => feed),
    ],
    child: MaterialApp(home: _Album(open: open)),
  ));
  await tester.pump(); // 앨범이 목록을 불러 둔다
  await tester.tap(find.text('열기'));
  await _settle(tester);
}

/// 사진 위에서 옆으로 민다. 음수면 왼쪽(더 예전 기록).
Future<void> _swipe(WidgetTester tester, double dx) async {
  await tester.fling(find.byType(PageView), Offset(dx, 0), 1500);
  await _settle(tester);
}

final _a = _post('a', length: 51.0, location: '창천동');
final _b = _post('b', length: 45.5, location: '소양강');
final _c = _post('c', length: 38.0, location: '충주호');

Matcher _sizeNear(double w, double h) => isA<Size>()
    .having((s) => s.width, 'width', closeTo(w, 0.01))
    .having((s) => s.height, 'height', closeTo(h, 0.01));

void main() {
  group('사진 크기', () {
    test('recordPhotoSize: 세로 3:4 는 폭 가득', () {
      expect(recordPhotoSize(width: 430, maxHeight: 621, aspect: 0.75),
          _sizeNear(430, 573.33));
    });

    test('recordPhotoSize: 아주 긴 사진은 높이 상한에서 멈추고 폭이 준다', () {
      expect(recordPhotoSize(width: 430, maxHeight: 621, aspect: 0.5),
          _sizeNear(310.5, 621));
    });

    test('recordPhotoSize: 가로 4:3 은 폭 가득', () {
      expect(recordPhotoSize(width: 430, maxHeight: 621, aspect: 4 / 3),
          _sizeNear(430, 322.5));
    });

    testWidgets('사진은 잘리지 않게 그린다', (tester) async {
      _phone(tester);
      await _openAlone(tester, _post('a', length: 51.0));

      final image = tester.widget<CachedNetworkImage>(find.descendant(
          of: _photoOf('a'), matching: find.byType(CachedNetworkImage)));
      expect(image.fit, BoxFit.contain);
    });

    testWidgets('모양 값이 없으면 3:4 세로 틀로 잡는다', (tester) async {
      _phone(tester);
      await _openAlone(tester, _post('a', length: 51.0));

      expect(tester.getSize(_photoOf('a')), _sizeNear(430, 573.33));
    });

    testWidgets('저장된 모양 값으로 틀을 잡는다', (tester) async {
      _phone(tester);
      await _openAlone(tester, _post('a', length: 51.0, aspectRatio: 4 / 3));

      expect(tester.getSize(_photoOf('a')), _sizeNear(430, 322.5));
    });

    testWidgets('사진을 불러오면 실제 사진 모양으로 틀을 바꾼다', (tester) async {
      _phone(tester);
      // 앞 테스트들의 'a' 사진은 테스트 안에서 못 불러와 늦게 캐시에서
      // 지워진다(evict) — 그 지우기가 여기 넣은 사진을 지우지 않게 따로 둔다.
      final post = _post('real', length: 51.0, aspectRatio: 0.8);
      // 저장 값은 올릴 때 0.8 아래를 0.8 로 묶는다. 실제 휴대폰 사진은 3:4.
      final image =
          await tester.runAsync(() => createTestImage(width: 30, height: 40));
      PaintingBinding.instance.imageCache.putIfAbsent(
        CachedNetworkImageProvider(post.imageUrl),
        () => OneFrameImageStreamCompleter(
            SynchronousFuture(ImageInfo(image: image!))),
      );
      addTearDown(PaintingBinding.instance.imageCache.clear);

      await _openAlone(tester, post);
      await tester.pump();

      expect(tester.getSize(_photoOf('real')), _sizeNear(430, 573.33));
    });
  });

  group('옆으로 넘기기', () {
    testWidgets('누른 기록에서 시작하고 제목 옆에 몇 번째인지 보인다', (tester) async {
      _phone(tester);
      await _openFromAlbum(tester, _b, list: [_a, _b, _c]);

      expect(find.text('45.5'), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget);
    });

    testWidgets('왼쪽으로 밀면 더 예전, 오른쪽으로 밀면 더 최근 기록이다', (tester) async {
      _phone(tester);
      await _openFromAlbum(tester, _b, list: [_a, _b, _c]);

      await _swipe(tester, -300);
      expect(find.text('38.0'), findsOneWidget);
      expect(find.text('3 / 3'), findsOneWidget);

      await _swipe(tester, 300);
      await _swipe(tester, 300);
      expect(find.text('51.0'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);
    });

    testWidgets('기록 목록이 없으면 그 한 장만 보이고 몇 번째 표시가 없다', (tester) async {
      _phone(tester);
      await _openFromAlbum(tester, _b,
          records: (ref) => Completer<List<Post>>().future);

      expect(find.text('45.5'), findsOneWidget);
      expect(find.textContaining(' / '), findsNothing);

      await _swipe(tester, -300);
      expect(find.text('45.5'), findsOneWidget);
    });

    testWidgets('보는 도중 기록 목록이 바뀌어도 보고 있던 기록이 그대로다', (tester) async {
      _phone(tester);
      final listNow = StateProvider<List<Post>>((ref) => [_a, _b, _c]);
      await _openFromAlbum(tester, _b,
          records: (ref) async => ref.watch(listNow));

      // 보관함 사진이 올라가 목록 맨 앞에 새 기록이 끼어든다.
      ProviderScope.containerOf(
              tester.element(find.byType(_Album, skipOffstage: false)))
          .read(listNow.notifier)
          .state = [_post('n', length: 60.0), _a, _b, _c];
      await _settle(tester);

      expect(find.text('45.5'), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget);
    });

    testWidgets('넘긴 뒤 수정하기는 보고 있는 기록을 고친다', (tester) async {
      _phone(tester);
      await _openFromAlbum(tester, _b,
          list: [_a, _b, _c], user: _user('u1'), feed: _FakeFeed());

      await _swipe(tester, -300);
      await tester.tap(find.byIcon(LucideIcons.moreHorizontal));
      await _settle(tester);
      await tester.tap(find.text('수정하기'));
      await _settle(tester);

      expect(
          find.byWidgetPredicate(
              (w) => w is TextField && w.controller?.text == '충주호'),
          findsOneWidget);
    });

    testWidgets('수정을 저장하면 보고 있던 기록의 장소가 바로 바뀐다', (tester) async {
      _phone(tester);
      final feed = _FakeFeed();
      await _openFromAlbum(tester, _b,
          list: [_a, _b, _c], user: _user('u1'), feed: feed);

      await _swipe(tester, -300);
      await tester.tap(find.byIcon(LucideIcons.moreHorizontal));
      await _settle(tester);
      await tester.tap(find.text('수정하기'));
      await _settle(tester);
      await tester.enterText(
          find.byWidgetPredicate(
              (w) => w is TextField && w.controller?.text == '충주호'),
          '대청호');
      await tester.tap(find.text('저장'));
      await _settle(tester);

      expect(feed.edited, ['c']);
      expect(find.text('대청호'), findsOneWidget);
      expect(find.text('3 / 3'), findsOneWidget);
    });

    testWidgets('넘긴 뒤 삭제하면 보고 있던 기록을 지운다', (tester) async {
      _phone(tester);
      final feed = _FakeFeed();
      await _openFromAlbum(tester, _b,
          list: [_a, _b, _c], user: _user('u1'), feed: feed);

      await _swipe(tester, -300);
      await tester.tap(find.byIcon(LucideIcons.moreHorizontal));
      await _settle(tester);
      await tester.tap(find.text('기록 삭제'));
      await _settle(tester);
      await tester.drag(find.byType(SlideToConfirm), const Offset(500, 0));
      await _settle(tester);

      expect(feed.deleted, ['c']);
      expect(find.text('열기'), findsOneWidget);
    });

    testWidgets('지도 위에서 옆으로 밀어도 기록이 넘어간다', (tester) async {
      _phone(tester);
      final withMap =
          _post('m', length: 45.5, location: '소양강', lat: 37.9, lng: 127.8);
      await _openFromAlbum(tester, withMap, list: [_a, withMap]);
      expect(find.text('2 / 2'), findsOneWidget);

      final mapTop = tester.getTopLeft(find.byType(FlutterMap));
      await tester.flingFrom(
          mapTop + const Offset(200, 40), const Offset(300, 0), 1500);
      await _settle(tester);

      expect(find.text('1 / 2'), findsOneWidget);
    });

    testWidgets('아이폰에서 왼쪽 끝을 밀면 앨범으로 돌아간다', (tester) async {
      _phone(tester);
      await _openFromAlbum(tester, _b, list: [_a, _b, _c]);

      await tester.dragFrom(const Offset(5, 400), const Offset(420, 0));
      await _settle(tester);

      expect(find.text('열기'), findsOneWidget);
      expect(find.byType(PersonalRecordDetailScreen), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
