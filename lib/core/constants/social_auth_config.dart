/// 구글·애플 로그인 설정값.
///
/// OAuth 클라이언트 ID 는 비밀값이 아니다(앱 안에 그대로 들어가고 토큰
/// 검증용으로만 쓰인다). 그래서 .env 가 아니라 여기에 둔다.
/// 시크릿(웹 클라이언트 시크릿)은 Supabase 대시보드에만 넣는다 — 여기 X.
class SocialAuthConfig {
  SocialAuthConfig._();

  /// Google Cloud 콘솔 → OAuth 클라이언트 "웹 애플리케이션" 의 ID.
  /// 안드로이드·iOS 둘 다 이 값으로 ID 토큰을 받고, Supabase 가 이 ID 로 검증한다.
  static const String googleWebClientId =
      '241611104059-v357jmr3nvbdq0fi7krfhrgts40vippb.apps.googleusercontent.com';

  /// Google Cloud 콘솔 → OAuth 클라이언트 "iOS" 의 ID.
  /// 바꿀 때 ios/Runner/Info.plist 의 CFBundleURLSchemes 에 이 ID 를 거꾸로 뒤집은
  /// 값(com.googleusercontent.apps.XXXX)도 같이 넣어야 한다.
  static const String googleIosClientId =
      '241611104059-41493r6n1fgkpjq8sensr1tbu4av4rte.apps.googleusercontent.com';

  static bool get isGoogleConfigured => googleWebClientId.isNotEmpty;
}
