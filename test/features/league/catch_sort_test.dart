import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/data/catch_sort.dart';
import 'package:fishing_competition/features/feed/data/post_model.dart';

/// 정렬만 보는 테스트라 글에 필요한 최소값만 채운다.
Post _post({
  required String id,
  double? length,
  double? weight,
  required DateTime createdAt,
}) =>
    Post(
      id: id,
      userId: 'u1',
      imageUrl: '',
      length: length,
      weight: weight,
      createdAt: createdAt,
    );

final _t0 = DateTime(2026, 12, 16, 9);

void main() {
  group('sizeKeyRule — 리그 규칙이 크기의 뜻을 정한다', () {
    test('무게 리그는 무게로 잰다', () {
      expect(sizeKeyRule('무게'), CatchSizeKey.weight);
    });

    test('길이 계열 규칙은 모두 길이로 잰다', () {
      for (final rule in ['최대어', '합산 길이', '마릿수']) {
        expect(sizeKeyRule(rule), CatchSizeKey.length, reason: rule);
      }
    });

    test('모르는 규칙이 와도 길이로 잰다', () {
      // 서버에 새 규칙이 생겨도 화면이 빈 목록을 그리지 않게 한다.
      expect(sizeKeyRule('포인트전'), CatchSizeKey.length);
    });
  });

  group('sortCatches — 잡은 순서', () {
    test('받은 순서를 그대로 둔다', () {
      // 목록은 서버가 이미 최신순으로 준다. 다시 정렬하지 않는다.
      final posts = [
        _post(id: 'a', length: 30, createdAt: _t0),
        _post(id: 'b', length: 50, createdAt: _t0.subtract(const Duration(hours: 1))),
      ];

      final out = sortCatches(posts, CatchSortOrder.caught, CatchSizeKey.length);

      expect(out.map((p) => p.id), ['a', 'b']);
    });

    test('원본 목록을 건드리지 않는다', () {
      final posts = [
        _post(id: 'a', length: 30, createdAt: _t0),
        _post(id: 'b', length: 50, createdAt: _t0),
      ];

      sortCatches(posts, CatchSortOrder.size, CatchSizeKey.length);

      expect(posts.map((p) => p.id), ['a', 'b'],
          reason: '리버팟이 들고 있는 목록을 제자리에서 뒤집으면 안 된다');
    });
  });

  group('sortCatches — 크기순', () {
    test('길이가 긴 것이 위로 온다', () {
      final posts = [
        _post(id: '작은', length: 32.5, createdAt: _t0),
        _post(id: '큰', length: 58.1, createdAt: _t0),
        _post(id: '중간', length: 44, createdAt: _t0),
      ];

      final out = sortCatches(posts, CatchSortOrder.size, CatchSizeKey.length);

      expect(out.map((p) => p.id), ['큰', '중간', '작은']);
    });

    test('무게 기준이면 무게로 줄 세운다', () {
      // 길이와 무게가 반대로 매겨진 목록 — 무게만 봐야 한다.
      final posts = [
        _post(id: '가벼움', length: 60, weight: 500, createdAt: _t0),
        _post(id: '무거움', length: 40, weight: 3000, createdAt: _t0),
      ];

      final out = sortCatches(posts, CatchSortOrder.size, CatchSizeKey.weight);

      expect(out.map((p) => p.id), ['무거움', '가벼움']);
    });

    test('값이 없는 조과는 맨 아래로 간다', () {
      // 길이를 안 적고 올린 사진이 제일 위에 오면 큰 고기를 보러 온
      // 사람이 빈 칸부터 본다.
      final posts = [
        _post(id: '없음', createdAt: _t0),
        _post(id: '있음', length: 35, createdAt: _t0),
      ];

      final out = sortCatches(posts, CatchSortOrder.size, CatchSizeKey.length);

      expect(out.map((p) => p.id), ['있음', '없음']);
    });

    test('값이 없는 것끼리는 최근 것이 위로 온다', () {
      final posts = [
        _post(id: '예전', createdAt: _t0.subtract(const Duration(hours: 2))),
        _post(id: '최근', createdAt: _t0),
      ];

      final out = sortCatches(posts, CatchSortOrder.size, CatchSizeKey.length);

      expect(out.map((p) => p.id), ['최근', '예전']);
    });

    test('같은 크기끼리는 최근 것이 위로 온다', () {
      // Dart 의 sort 는 같은 값의 순서를 보장하지 않는다. 비기면
      // 잡은 시각으로 갈라야 누를 때마다 순서가 바뀌지 않는다.
      final posts = [
        _post(id: '예전', length: 45, createdAt: _t0.subtract(const Duration(hours: 3))),
        _post(id: '최근', length: 45, createdAt: _t0),
        _post(id: '중간', length: 45, createdAt: _t0.subtract(const Duration(hours: 1))),
      ];

      final out = sortCatches(posts, CatchSortOrder.size, CatchSizeKey.length);

      expect(out.map((p) => p.id), ['최근', '중간', '예전']);
    });

    test('무게 기준인데 무게가 없으면 길이로 대신하지 않는다', () {
      // 무게 리그에서 길이만 적힌 조과를 길이로 끼워 넣으면 두 단위가
      // 한 줄에 섞인다. 값 없음으로 보고 아래로 내린다.
      final posts = [
        _post(id: '길이만', length: 60, createdAt: _t0),
        _post(id: '무게있음', weight: 100, createdAt: _t0),
      ];

      final out = sortCatches(posts, CatchSortOrder.size, CatchSizeKey.weight);

      expect(out.map((p) => p.id), ['무게있음', '길이만']);
    });

    test('빈 목록도 그대로 빈 목록이다', () {
      expect(sortCatches(const <Post>[], CatchSortOrder.size, CatchSizeKey.length),
          isEmpty);
    });
  });
}
