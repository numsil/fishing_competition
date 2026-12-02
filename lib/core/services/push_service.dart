import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../router/open_notification_route.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../deep_link/deep_link_service.dart';
import '../../features/notifications/data/notification_repository.dart';

/// FCM 토큰 등록·권한 요청·알림 탭 라우팅을 담당.
class PushService {
  PushService(this._router);
  final GoRouter _router;

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _messageOpenedSub;
  StreamSubscription<AuthState>? _authSub;

  /// 로컬 알림 플러그인.
  ///
  /// 지금은 **아무것도 띄우지 않는다** — 포그라운드 알림은 앱 안 배너가
  /// 맡는다. 채널 생성과 탭 콜백만 남아 있다 (정리 대상).
  final _local = FlutterLocalNotificationsPlugin();

  /// 포그라운드 알림 채널. 백그라운드 FCM 알림은 Firebase SDK 가 만드는
  /// 기본 채널을 쓴다 — 매니페스트의 default_notification_channel_id 를
  /// 이 채널로 바꾸면 통일되지만, 채널이 없을 때 백그라운드 알림이 조용히
  /// 안 뜨는 위험이 있어 건드리지 않았다.
  static const _channel = AndroidNotificationChannel(
    'huk_foreground',
    '앱 사용 중 알림',
    description: '앱을 보고 있을 때 도착한 알림',
    importance: Importance.high,
  );

  Future<void> start() async {
    final messaging = FirebaseMessaging.instance;

    // 권한 요청 (iOS 필수, Android 13+ 권장)
    await messaging.requestPermission();

    await _setupForeground(messaging);

    await _registerToken(messaging);
    _tokenRefreshSub = messaging.onTokenRefresh.listen((t) => _saveToken(t));

    // 세션이 생기는 모든 경우에 토큰 등록.
    // 자동 로그인(세션 복원)은 signedIn 이 아니라 initialSession 이벤트라서
    // session != null 전체를 처리해야 토큰이 누락되지 않는다.
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.session != null) {
        _registerToken(messaging);
      }
    });

    // 종료 상태에서 알림 탭으로 앱이 열린 경우
    final initial = await messaging.getInitialMessage();
    if (initial != null) _handleTap(initial);

    // 백그라운드(앱 살아있음)에서 알림 탭
    _messageOpenedSub =
        FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);
  }

  /// 포그라운드에서 **시스템 알림을 끈다**.
  ///
  /// 앱이 켜져 있는 동안의 알림은 앱 안 배너(NotificationBannerHost)가
  /// 맡는다. iOS 는 `setForegroundNotificationPresentationOptions` 의
  /// `alert` 가 시스템 배너를 그리게 하는 옵션이라, 켜 두면 같은 알림이
  /// 배너와 시스템 양쪽에 두 번 뜬다. 앱 아이콘 배지는 남긴다 — 그건
  /// 겹치는 표시가 아니라 누적 표시다.
  ///
  /// Android 는 FCM SDK 가 포그라운드에서 시스템 알림을 그리지 않으므로
  /// 끌 것이 없다.
  Future<void> _setupForeground(FirebaseMessaging messaging) async {
    try {
      if (Platform.isIOS) {
        await messaging.setForegroundNotificationPresentationOptions(
          alert: false,
          badge: true,
          sound: false,
        );
        return;
      }

      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: _onLocalTap,
      );
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_channel);
    } catch (e) {
      if (kDebugMode) debugPrint('[Push] foreground setup error: $e');
    }
  }

  /// 로컬 알림 탭 → FCM 알림 탭과 같은 경로로 라우팅.
  void _onLocalTap(NotificationResponse res) {
    final raw = res.payload;
    if (raw == null || raw.isEmpty) return;
    try {
      final data = (jsonDecode(raw) as Map).cast<String, dynamic>();
      _route(
        data['type'] as String? ?? '',
        data['target_id'] as String?,
        data['actor_id'] as String?,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('[Push] local tap payload error: $e');
    }
  }

  void dispose() {
    _tokenRefreshSub?.cancel();
    _messageOpenedSub?.cancel();
    _authSub?.cancel();
  }

  Future<void> _registerToken(FirebaseMessaging messaging) async {
    try {
      // iOS: FCM 토큰은 APNs 토큰이 준비된 뒤에야 발급된다. 준비될 때까지 대기.
      if (Platform.isIOS) {
        var apns = await messaging.getAPNSToken();
        var tries = 0;
        while (apns == null && tries < 15) {
          await Future.delayed(const Duration(milliseconds: 500));
          apns = await messaging.getAPNSToken();
          tries++;
        }
        if (apns == null) {
          if (kDebugMode) debugPrint('[Push] APNS token 아직 없음 → 등록 보류');
          return;
        }
      }
      final token = await messaging.getToken();
      if (token != null) await _saveToken(token);
    } catch (e) {
      if (kDebugMode) debugPrint('[Push] token error: $e');
    }
  }

  Future<void> _saveToken(String token) async {
    final supabase = Supabase.instance.client;
    if (supabase.auth.currentUser == null) return;
    final platform = Platform.isIOS ? 'ios' : 'android';
    await NotificationRepository(supabase).upsertDeviceToken(token, platform);
  }

  void _handleTap(RemoteMessage message) {
    final data = message.data;
    _route(
      data['type'] as String? ?? '',
      data['target_id'] as String?,
      data['actor_id'] as String?,
    );
  }

  void _route(String type, String? targetId, String? actorId) {
    final route = routeFromNotification(type, targetId, actorId: actorId);
    if (route != null) openNotificationRoute(_router, route);
  }
}
