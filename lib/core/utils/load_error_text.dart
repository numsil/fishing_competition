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

  // users 행이 없는 계정. `get_user_profile_summary` 는 이때 **200 에 본문
  // null** 을 주므로 서버 로그만 보면 정상처럼 보이고, 저장소는 이 예외로
  // 바꿔 던진다. 다시 시도해도 결과가 같으니 그런 말을 해선 안 된다.
  if (s.contains('User not found')) {
    return (
      title: '계정 정보를 찾을 수 없어요',
      hint: '로그아웃 후 다시 로그인해보세요. 그래도 안 되면 support@nakstar.app 으로 문의해주세요.',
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

/// 동작이 실패했을 때 보여줄 한 줄.
///
/// [loadErrorText] 는 화면이 못 떠올랐을 때(불러오기)를 위한 것이고, 이쪽은
/// 사용자가 무언가를 눌러서 한 일이 실패했을 때(개설·삭제·저장…)를 위한
/// 것이다. 둘을 구분하는 이유는 할 말이 다르기 때문이다 — 전자는 '없다',
/// 후자는 '못 했다' 다.
///
/// [failed] 는 무엇을 못 했는지 **완성된 문장**으로 준다:
/// '리그를 개설하지 못했어요.' 처럼. 뒤에 이유 한 마디가 붙는다.
///
/// 서버가 한국어로 보낸 설명이 있으면 그것을 그대로 쓴다. 트리거가
/// `'참가자가 2명 이상이어야 대회를 시작할 수 있습니다.'` 처럼 사람에게
/// 할 말을 이미 써 보냈다면, 우리가 '잠시 뒤 다시 시도해주세요' 로 덮는 건
/// 거짓말이 된다 — 다시 시도해도 똑같이 막힌다.
String actionErrorText(Object error, {required String failed}) {
  final fromServer = serverMessage(error);
  if (fromServer != null) return fromServer;

  final s = error.toString();

  if (s.contains('SocketException') ||
      s.contains('Failed host lookup') ||
      s.contains('ClientException') ||
      s.contains('TimeoutException')) {
    return '$failed 연결을 확인하고 다시 시도해주세요.';
  }

  if (s.contains('PGRST116') || s.contains('0 rows')) {
    return '$failed 이미 지워졌을 수 있어요.';
  }

  if (s.contains('JWT') ||
      s.contains('permission denied') ||
      s.contains('42501')) {
    return '$failed 권한이 없어요. 로그아웃 후 다시 로그인해보세요.';
  }

  // 23505 = unique 위반. 같은 것을 두 번 보낸 경우가 대부분이다.
  if (s.contains('23505') || s.contains('duplicate key')) {
    return '$failed 이미 처리된 것 같아요.';
  }

  return '$failed 잠시 뒤 다시 시도해주세요.';
}

/// 서버가 **한국어로** 써 보낸 설명만 꺼낸다. 없으면 null.
///
/// 한글이 들어 있는지로 가린다. 서버의 영문 메시지(`Cannot coerce the
/// result to a single JSON object`)는 사용자에게 보여줄 글이 아니고,
/// 한국어 메시지는 사람에게 할 말로 적어 둔 것이기 때문이다.
String? serverMessage(Object error) {
  final s = error.toString();

  // PostgrestException(message: ..., code: ..., ...) 에서 message 만.
  final m = RegExp(r'message:\s*(.*?)(?:,\s*code:|\)$)', dotAll: true).firstMatch(s);
  final raw = (m != null ? m.group(1) : s).toString().trim();

  final body = raw.startsWith('Exception:')
      ? raw.substring('Exception:'.length).trim()
      : raw;

  if (body.isEmpty || !_hasHangul(body)) return null;
  // 너무 길면 설명이 아니라 덤프일 가능성이 높다.
  if (body.length > 120) return null;
  // 이미 문장이 끝난 모양이면 그대로 둔다. '…(현재 1명)' 처럼 괄호로
  // 끝나는 설명에 마침표를 더 붙이면 어색하다.
  const closed = ['.', '!', '?', ')'];
  return closed.any(body.endsWith) ? body : '$body.';
}

bool _hasHangul(String s) {
  for (final c in s.codeUnits) {
    if (c >= 0xAC00 && c <= 0xD7A3) return true;
  }
  return false;
}
