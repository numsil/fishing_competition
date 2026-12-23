import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    }
    application.registerForRemoteNotifications()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // 촬영 시각 확인용 스톱워치 (lib/core/services/capture_clock.dart).
    // CLOCK_MONOTONIC 은 잠든 동안에도 흐른다. systemUptime / CLOCK_UPTIME_RAW 는
    // 잠든 시간을 빼서 화면을 끈 동안의 시간이 사라지므로 쓰지 않는다.
    let clock = FlutterMethodChannel(
      name: "nakstar/monotonic_clock",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    clock.setMethodCallHandler { call, result in
      if call.method == "elapsedRealtimeMs" {
        result(NSNumber(value: Int64(clock_gettime_nsec_np(CLOCK_MONOTONIC) / 1_000_000)))
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
