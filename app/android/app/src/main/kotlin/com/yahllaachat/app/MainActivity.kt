package com.yahllaachat.app

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hands a package name to the launcher. A browser will not do this handover (Chrome opens the
 * Play Store page instead), so the payment card asks here: getLaunchIntentForPackage is the one
 * call that always reaches an app that is installed, and it returns null when it is not.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "yahllaa/apps")
            .setMethodCallHandler { call, result ->
                if (call.method != "open") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val packageName = call.argument<String>("package")
                if (packageName.isNullOrBlank()) {
                    result.error("no_package", "package name is required", null)
                    return@setMethodCallHandler
                }
                val intent = packageManager.getLaunchIntentForPackage(packageName)
                if (intent == null) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                try {
                    startActivity(intent)
                    result.success(true)
                } catch (error: Exception) {
                    result.error("launch_failed", error.message, null)
                }
            }
    }
}
