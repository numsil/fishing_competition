/// 서버 예외를 사람이 읽을 두 줄로 바꾼다.
///
/// 예외 문장을 그대로 띄우면 사용자는 이런 글을 읽게 된다:
/// `PostgrestException(message: Cannot coerce the result to a single JSON
/// object, code: PGRST116, details: The result contains 0 rows, hint: null)`
/// 무슨 일이 일어났는지도, 무엇을 하면 되는지도 알 수 없다.
///
/// [subject] 는 못 불러온 것의 이름이다 — '리그', '프로필', '상품' 처럼.
({String title, String hint}) loadErrorText(
  Object error, {
  String subject = '내용',
}) {
  final s = error.toString();

  // PostgREST 는 한 행을 기대했는데 0행일 때 이 코드를 준다. 그 행이
  // 사라졌다는 뜻이므로 '못 불러왔다' 가 아니라 '없다' 고 말해야 한다.
  if (s.contains('PGRST116') || s.contains('0 rows')) {
    return (
      title: '삭제된 $subject입니다',
      hint: '개설자가 지웠거나 비공개로 바뀌었을 수 있어요.',
    );
  }

  if (s.contains('SocketException') ||
      s.contains('Failed host lookup') ||
      s.contains('ClientException') ||
      s.contains('TimeoutException')) {
    return (
      title: '연결이 끊겼어요',
      hint: '네트워크를 확인하고 다시 시도해주세요.',
    );
  }

  // 권한 문제. 로그인이 풀렸거나 접근이 막힌 경우다.
  if (s.contains('JWT') ||
      s.contains('permission denied') ||
      s.contains('42501')) {
    return (
      title: '권한이 없어요',
      hint: '로그아웃 후 다시 로그인해보세요.',
    );
  }

  return (
    title: '$subject${objectParticle(subject)} 불러오지 못했어요',
    hint: '잠시 뒤 다시 시도해주세요.',
  );
}

/// 목적격 조사 — 받침이 있으면 '을', 없으면 '를'.
///
/// '리그을(를)' 처럼 괄호를 치면 기계가 쓴 글로 읽힌다.
String objectParticle(String word) {
  if (word.isEmpty) return '를';
  final code = word.codeUnitAt(word.length - 1);
  // 한글 음절 영역이 아니면(영문·숫자) 안전하게 '를'.
  if (code < 0xAC00 || code > 0xD7A3) return '를';
  return (code - 0xAC00) % 28 == 0 ? '를' : '을';
}
