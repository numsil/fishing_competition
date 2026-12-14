package com.glution.nakstar

import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 촬영 시각 확인용 스톱워치 (lib/core/services/capture_clock.dart).
        // 폰 시계를 바꿔도 영향이 없고, 잠든 동안에도 흐른다.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nakstar/monotonic_clock")
            .setMethodCallHandler { call, result ->
                if (call.method == "elapsedRealtimeMs") {
                    result.success(SystemClock.elapsedRealtime())
                } else {
                    result.notImplemented()
                }
            }
    }
}
