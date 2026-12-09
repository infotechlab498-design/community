package com.neighborhub1.app

import android.Manifest
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.neighborhub1.app/water_reminders",
        ).setMethodCallHandler { call, result ->
            val channelId = call.argument<String>("channelId")
            when (call.method) {
                "status" -> {
                    val manager = getSystemService(NotificationManager::class.java)
                    val appEnabled = manager?.areNotificationsEnabled() == true
                    val channelBlocked =
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            channelId != null &&
                            manager?.getNotificationChannel(channelId)?.importance ==
                                NotificationManager.IMPORTANCE_NONE
                    val hasRuntimePermission =
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
                    result.success(
                        mapOf(
                            "enabled" to (appEnabled && !channelBlocked),
                            "runtimePermissionAvailable" to (hasRuntimePermission && !channelBlocked),
                            "showRationale" to (
                                hasRuntimePermission && shouldShowRequestPermissionRationale(
                                    Manifest.permission.POST_NOTIFICATIONS,
                                )
                            ),
                        ),
                    )
                }
                "openSettings" -> result.success(openNotificationSettings(channelId))
                else -> result.notImplemented()
            }
        }
    }

    private fun openNotificationSettings(channelId: String?): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            val openChannel = manager?.areNotificationsEnabled() == true &&
                channelId != null &&
                manager?.getNotificationChannel(channelId)?.importance == NotificationManager.IMPORTANCE_NONE
            val intent = Intent(
                if (openChannel) Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS
                else Settings.ACTION_APP_NOTIFICATION_SETTINGS,
            ).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            if (openChannel) intent.putExtra(Settings.EXTRA_CHANNEL_ID, channelId)
            if (openSettingsActivity(intent)) return true
        }
        return openSettingsActivity(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).setData(
                Uri.fromParts("package", packageName, null),
            ),
        )
    }

    private fun openSettingsActivity(intent: Intent): Boolean =
        try {
            startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
}
