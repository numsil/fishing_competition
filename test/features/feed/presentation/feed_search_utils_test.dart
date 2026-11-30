import 'package:fishing_competition/features/feed/data/post_model.dart';
import 'package:fishing_competition/features/feed/presentation/utils/feed_search_utils.dart';
import 'package:flutter_test/flutter_test.dart';

Post _post({required String username, String? caption, String userKey = ''}) =>
    Post(
      id: 'id',
      userId: 'uid',
      imageUrl: '',
      createdAt: DateTime.now(),
      username: username,
      userKey: userKey,
      caption: caption,
    );

void main() {
  group('extractHashtags', () {
    test('캡션에서 해시태그 추출', () {
      expect(extractHashtags('#배스 #루어낚시 좋은 날씨'), ['#배스', '#루어낚시']);
    });
    test('해시태그 없으면 빈 리스트', () {
      expect(extractHashtags('태그 없음'), []);
    });
    test('null 캡션이면 빈 리스트', () {
      expect(extractHashtags(null), []);
    });
    test('빈 문자열이면 빈 리스트', () {
      expect(extractHashtags(''), []);
    });
  });

  group('filterPosts', () {
    final posts = [
      _post(username: '김민준', caption: '#배스 #루어낚시'),
      _post(username: '이서연', caption: '#잉어'),
      _post(username: '배스왕', caption: '맑은 날'),
    ];

    test('빈 쿼리는 전체 반환', () {
      expect(filterPosts(posts, '').length, 3);
    });

    test('공백만 있는 쿼리는 전체 반환', () {
      expect(filterPosts(posts, '   ').length, 3);
    });

    test('유저명 부분 일치 필터링', () {
      final r = filterPosts(posts, '민준');
      expect(r.length, 1);
      expect(r.first.username, '김민준');
    });

    test('# 포함 태그로 필터링', () {
      expect(filterPosts(posts, '#배스').length, 1);
    });

    test('# 없이 태그로 필터링 — 태그 + 유저명 모두 매칭', () {
      // 김민준(#배스 태그) + 배스왕(유저명) 둘 다 매칭
      expect(filterPosts(posts, '배스').length, 2);
    });

    test('대소문자 무시', () {
      expect(filterPosts(posts, '서연').length, 1);
    });

    test('일치하는 결과 없으면 빈 리스트', () {
      expect(filterPosts(posts, '고등어').length, 0);
    });
  });

  group('고유 유저명으로도 찾는다', () {
    final posts = [
      _post(username: '홍길동', userKey: 'gildong', caption: '오늘 조황'),
      _post(username: '빌런', userKey: 'villain', caption: '한 마리'),
    ];

    test('고유 유저명 일부로 찾는다', () {
      expect(filterPosts(posts, 'villa').length, 1);
      expect(filterPosts(posts, 'villa').first.username, '빌런');
    });

    test('대소문자를 가리지 않는다', () {
      expect(filterPosts(posts, 'GILDONG').length, 1);
    });

    test('앞의 @ 는 떼고 본다 — 피드에 @villain 으로 보인다', () {
      expect(filterPosts(posts, '@villain').length, 1);
    });

    test('닉네임 검색은 그대로 된다', () {
      expect(filterPosts(posts, '홍길동').length, 1);
    });
  });

  group('장소로 찾기', () {
    // '대호만' 같은 낚시터 이름은 캡션이 아니라 위치에만 적혀 있는 글이
    // 대부분이다. 거기서 못 찾으면 검색이 비어 보인다.
    final atPlace = <Post>[
      Post(
        id: 'p9',
        userId: 'u9',
        username: '낚시왕',
        userKey: 'king',
        imageUrl: '',
        createdAt: DateTime(2026, 12, 1),
        location: '대호만',
        caption: '오늘 조황 좋네요',
      ),
    ];

    test('위치에 있는 말로 찾는다', () {
      expect(filterPosts(atPlace, '대호만').length, 1);
    });

    test('일부만 쳐도 맞는다', () {
      expect(filterPosts(atPlace, '대호').length, 1);
    });

    test('없는 장소는 안 걸린다', () {
      expect(filterPosts(atPlace, '백곡지'), isEmpty);
    });
  });
}
