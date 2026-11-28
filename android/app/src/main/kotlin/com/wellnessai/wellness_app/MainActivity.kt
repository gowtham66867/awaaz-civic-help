package com.wellnessai.wellness_app

import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var privacyChannel: MethodChannel? = null

    private fun isPrivacyIntent(intent: Intent?): Boolean =
        intent?.action == "androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE" ||
        intent?.action == "android.intent.action.VIEW_PERMISSION_USAGE"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        privacyChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "wellness/health_privacy")
        privacyChannel?.setMethodCallHandler { call, result ->
            if (call.method == "isPrivacyLaunch") result.success(isPrivacyIntent(intent))
            else result.notImplemented()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (isPrivacyIntent(intent)) privacyChannel?.invokeMethod("openPrivacy", null)
    }
}
