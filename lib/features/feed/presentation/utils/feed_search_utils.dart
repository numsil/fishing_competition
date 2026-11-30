import '../../data/post_model.dart';

List<String> extractHashtags(String? caption) {
  if (caption == null || caption.isEmpty) return [];
  return caption
      .split(RegExp(r'\s+'))
      .where((w) => w.startsWith('#') && w.length > 1)
      .toList();
}

List<Post> filterPosts(List<Post> posts, String query) {
  final trimmed = query.trim();
  if (trimmed.isEmpty) return posts;

  final isHashtagQuery = trimmed.startsWith('#');
  final q = trimmed.toLowerCase().replaceAll('#', '');

  return posts.where((p) {
    // If query starts with #, only match hashtags
    if (isHashtagQuery) {
      return extractHashtags(p.caption)
          .any((t) => t.toLowerCase().replaceAll('#', '').contains(q));
    }

    // 닉네임·고유 유저명·캡션·해시태그를 모두 본다.
    //
    // 고유 유저명(userKey)을 빼면 프로필에 `@빌런` 으로 보이는 사람을
    // 그 이름 그대로 찾을 수 없다. 앞의 `@` 는 떼고 비교한다 — 피드에
    // `@빌런` 으로 표시되므로 그대로 따라 치는 사람이 있다.
    if (p.username.toLowerCase().contains(q)) return true;
    if (p.userKey.toLowerCase().contains(q.replaceAll('@', ''))) return true;
    if ((p.caption ?? '').toLowerCase().contains(q)) return true;
    // 장소도 본다. '대호만' 처럼 낚시터 이름으로 찾는 사람이 많은데,
    // 그 이름은 캡션이 아니라 위치에만 적혀 있는 글이 대부분이다.
    if ((p.location ?? '').toLowerCase().contains(q)) return true;
    return extractHashtags(p.caption)
        .any((t) => t.toLowerCase().replaceAll('#', '').contains(q));
  }).toList();
}
