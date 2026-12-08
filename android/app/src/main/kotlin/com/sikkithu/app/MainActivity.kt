package com.sikkithu.app

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.util.Log
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.os.Build
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import android.net.Uri
import java.io.File
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL = "com.sikkithu.app/core"
        private const val PREFS_NAME = "SikkithuPrefs"
    }

    private var upiResult: io.flutter.plugin.common.MethodChannel.Result? = null

    private val UPI_REQUEST_CODE = 123


    override fun onActivityResult(requestCode: Int, resultCode: Int, data: android.content.Intent?) {

        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode == UPI_REQUEST_CODE) {

            if (data != null) {

                val response = data.getStringExtra("response") ?: ""

                upiResult?.success(response)

            } else {

                upiResult?.success("FAILURE")

            }

            upiResult = null

        }

    }


    private val prefs by lazy { getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        try {
            AdbManager.init(this)
        } catch (t: Throwable) {
            Log.w("MainActivity", "AdbManager init notice: ${t.message}")
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {

                    // ── Service status ──────────────────────────────────
                    "isServiceEnabled" ->
                        result.success(isAccessibilityServiceEnabled())

                    "launchUPI" -> {
                        val uriStr = call.argument<String>("url") ?: ""
                        val intent = Intent(Intent.ACTION_VIEW)
                        intent.data = android.net.Uri.parse(uriStr)
                        val chooser = Intent.createChooser(intent, "Pay with")
                        upiResult = result
                        try {
                            startActivityForResult(chooser, UPI_REQUEST_CODE)
                        } catch (e: Exception) {
                            result.error("NO_UPI_APP", "No UPI app found", null)
                            upiResult = null
                        }
                    }

                    "openAccessibilitySettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        result.success(null)
                    }

                    "setAccessibilityEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        if (!AdbManager.isWriteSecureSettingsGranted(this)) {
                            result.success(mapOf("success" to false, "isEnabled" to isAccessibilityServiceEnabled()))
                        } else {
                            val ok = setAccessibilityServiceEnabledDirect(enabled)
                            result.success(mapOf("success" to ok, "isEnabled" to isAccessibilityServiceEnabled()))
                        }
                    }

                    // ── Setup Checkup & Battery/Overlay/Notification Helpers ──
                    "getSetupCheckupStatus" -> {
                        val isFreeByAdmin = prefs.getBoolean("isFreeByAdmin", false)
                        val subscriptionExpiryMs = prefs.getLong("subscriptionExpiryMs", 0L)
                        val isAppPurchased = prefs.getBoolean("isAppPurchased", false)
                        val hasActiveSub = isFreeByAdmin ||
                            (if (subscriptionExpiryMs > 0L) subscriptionExpiryMs > System.currentTimeMillis() else isAppPurchased)

                        val enabledAppIds = CoreHelperService.APP_CONFIGS
                            .filter { prefs.getBoolean(it.prefKeyEnabled, false) }
                            .map { it.prefKeyEnabled.removePrefix("enabled_") }

                        val globalLocations = (prefs.getString("global_active_locations", "") ?: "")
                            .split(",")
                            .map { it.trim() }
                            .filter { it.isNotEmpty() }

                        val isSmartFareAny = CoreHelperService.APP_CONFIGS.any {
                            val appId = it.prefKeyEnabled.removePrefix("enabled_")
                            prefs.getBoolean("${appId}_smartFareMode", false)
                        }

                        result.success(
                            mapOf(
                                "isAccessibilityEnabled" to isAccessibilityServiceEnabled(),
                                "isBatteryOptimizationDisabled" to isBatteryOptimizationDisabled(),
                                "canDrawOverlays" to isOverlayPermissionGranted(),
                                "isNotificationGranted" to isNotificationPermissionGranted(),
                                "isAdbConnected" to AdbManager.isConnected,
                                "isTcpip5555" to AdbManager.isTcpip5555,
                                "hasSecureSettings" to AdbManager.isWriteSecureSettingsGranted(this),
                                "hasActiveSubscription" to hasActiveSub,
                                "enabledAppIds" to enabledAppIds,
                                "activeLocationsCount" to globalLocations.size,
                                "isSmartFareActive" to isSmartFareAny,
                                "isHudEnabled" to prefs.getBoolean("isHUDEnabled", true),
                                "areAnimationsDisabled" to areAnimationsDisabled()
                            )
                        )
                    }

                    "disableSystemAnimations" -> {
                        setSystemAnimationsDisabled(true, result)
                    }

                    "setSystemAnimationsDisabled" -> {
                        val disable = call.argument<Boolean>("disable") ?: true
                        setSystemAnimationsDisabled(disable, result)
                    }

                    "requestIgnoreBatteryOptimization" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            try {
                                val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (e: Exception) {
                                try {
                                    startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                                    result.success(true)
                                } catch (e2: Exception) {
                                    result.success(false)
                                }
                            }
                        } else {
                            result.success(true)
                        }
                    }

                    "openOverlaySettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            try {
                                val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (e: Exception) {
                                try {
                                    val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                        data = Uri.parse("package:$packageName")
                                    }
                                    startActivity(fallback)
                                    result.success(true)
                                } catch (e2: Exception) {
                                    result.success(false)
                                }
                            }
                        } else {
                            result.success(true)
                        }
                    }

                    "openNotificationSettings" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                }
                                startActivity(intent)
                            } else {
                                val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                                startActivity(intent)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }

                    // ── In-App APK Installer ──────────────────────────
                    "canInstallPackages" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            result.success(packageManager.canRequestPackageInstalls())
                        } else {
                            result.success(true)
                        }
                    }

                    "openInstallPermissionSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivity(intent)
                            result.success(true)
                        } else {
                            result.success(true)
                        }
                    }

                    "installApk" -> {
                        val filePath = call.argument<String>("filePath")
                        if (filePath.isNullOrEmpty()) {
                            result.error("INVALID_PATH", "File path is empty", null)
                        } else {
                            val file = File(filePath)
                            if (!file.exists()) {
                                result.error("FILE_NOT_FOUND", "APK file does not exist: $filePath", null)
                            } else {
                                try {
                                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
                                        val settingsIntent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                                            data = Uri.parse("package:$packageName")
                                        }
                                        startActivity(settingsIntent)
                                        result.success(mapOf("status" to "PERMISSION_REQUIRED"))
                                    } else {
                                        val apkUri = FileProvider.getUriForFile(
                                            this,
                                            "$packageName.fileprovider",
                                            file
                                        )
                                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                            setDataAndType(apkUri, "application/vnd.android.package-archive")
                                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                        }
                                        startActivity(installIntent)
                                        result.success(mapOf("status" to "SUCCESS"))
                                    }
                                } catch (e: Exception) {
                                    Log.e("MainActivity", "Install APK error: ${e.message}", e)
                                    result.error("INSTALL_ERROR", e.message, null)
                                }
                            }
                        }
                    }

                    "disableAccessibility" -> {
                        val svc = CoreHelperService.instance
                        if (svc != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                            svc.disableForBanking(this)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }

                    "showCropBox" -> {
                        val appName = call.argument<String>("appName") ?: ""
                        CoreHelperService.instance?.showCropBoxSetup(appName)
                        result.success(null)
                    }

                    // ── HUD Toggle ──────────────────────────────────────
                    "setHUDEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        prefs.edit().putBoolean("isHUDEnabled", enabled).apply()
                        CoreHelperService.instance?.setHUDVisibility(enabled)
                        result.success(null)
                    }

                    // ── Auto Decline Toggle ─────────────────────────────
                    "setAutoDecline" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        prefs.edit().putBoolean("auto_decline_enabled", enabled).apply()
                        result.success(null)
                    }

                    // ── Avoid Drop Locations (Matching Filter Mode) ─────
                    "setAvoidDropSettings" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val locationsJson = call.argument<String>("locationsJson") ?: "[]"
                        prefs.edit()
                            .putBoolean("avoid_drop_enabled", enabled)
                            .putString("avoid_drop_locations", locationsJson)
                            .apply()
                        result.success(null)
                    }

                    // ── Location Profiles ───────────────────────────────
                    "setLocationProfiles" -> {
                        val profilesJson = call.argument<String>("profilesJson") ?: "[]"
                        val activeLocations = call.argument<String>("activeLocations") ?: ""
                        prefs.edit()
                            .putString("locationProfiles", profilesJson)
                            .putString("global_active_locations", activeLocations)
                            .remove("location_rapido")
                            .remove("location_uber")
                            .remove("location_ola")
                            .remove("location_azhai")
                            .apply()
                        result.success(null)
                    }

                    // ── Per-App: Set Enabled ────────────────────────────
                    // args: { "appId": "rapido", "enabled": true }
                    "setAppEnabled" -> {
                        val appId = call.argument<String>("appId") ?: ""
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val config = CoreHelperService.APP_CONFIGS.find {
                            it.prefKeyEnabled == "enabled_$appId"
                        }
                        if (config != null) {
                            prefs.edit().putBoolean(config.prefKeyEnabled, enabled).apply()
                            val loc = prefs.getString(config.prefKeyLocation, "Not set") ?: "Not set"
                            CoreHelperService.instance?.updateNotification(
                                buildActiveAppsText()
                            )
                            CoreHelperService.instance?.showInitialActiveHUD()
                            result.success(null)
                        } else {
                            result.error("NOT_FOUND", "App config not found: $appId", null)
                        }
                    }

                    // ── Per-App: Set Filters ────────────────────────────
                    // args: { "appId": "rapido", "pickupMin": 0.0, ... "priceMin": 0.0, "priceMax": 1000.0 }
                    "setAppFilters" -> {
                        val appId = call.argument<String>("appId") ?: ""
                        val pickupMin = call.argument<Double>("pickupMin")?.toFloat() ?: 0.0f
                        val pickupMax = call.argument<Double>("pickupMax")?.toFloat() ?: 5.0f
                        val dropMin = call.argument<Double>("dropMin")?.toFloat() ?: 0.0f
                        val dropMax = call.argument<Double>("dropMax")?.toFloat() ?: 50.0f
                        val priceMin = call.argument<Double>("priceMin")?.toFloat() ?: 0.0f
                        val priceMax = call.argument<Double>("priceMax")?.toFloat() ?: 1500.0f
                        
                        prefs.edit()
                            .putFloat("pickup_min_$appId", pickupMin)
                            .putFloat("pickup_max_$appId", pickupMax)
                            .putFloat("drop_min_$appId", dropMin)
                            .putFloat("drop_max_$appId", dropMax)
                            .putFloat("price_min_$appId", priceMin)
                            .putFloat("price_max_$appId", priceMax)
                            .apply()
                        result.success(null)
                    }

                    // ── Rapido: Set Custom Click Delay (0ms, 1ms, 10ms, 50ms) ───
                    "setRapidoClickDelay" -> {
                        val delayMs = (call.argument<Int>("delayMs") ?: 50).toLong().coerceAtLeast(0L)
                        prefs.edit().putLong("rapido_click_delay", delayMs).apply()
                        android.util.Log.d("SikkithuApp", "[RapidoSpeed] Saved click delay -> ${delayMs}ms")
                        result.success(true)
                    }

                    // ── Global: Set Filters for all apps ─────────────────
                    // args: { "pickupMin": 0.0, "pickupMax": 5.0, "dropMin": 0.0, "dropMax": 50.0, "priceMin": 0.0, "priceMax": 1500.0 }
                    "setGlobalFilters" -> {
                        val pickupMin = call.argument<Double>("pickupMin")?.toFloat() ?: 0.0f
                        val pickupMax = call.argument<Double>("pickupMax")?.toFloat() ?: 5.0f
                        val dropMin = call.argument<Double>("dropMin")?.toFloat() ?: 0.0f
                        val dropMax = call.argument<Double>("dropMax")?.toFloat() ?: 50.0f
                        val priceMin = call.argument<Double>("priceMin")?.toFloat() ?: 0.0f
                        val priceMax = call.argument<Double>("priceMax")?.toFloat() ?: 1500.0f

                        val editor = prefs.edit()
                        editor.putFloat("global_pickup_min", pickupMin)
                        editor.putFloat("global_pickup_max", pickupMax)
                        editor.putFloat("global_drop_min", dropMin)
                        editor.putFloat("global_drop_max", dropMax)
                        editor.putFloat("global_price_min", priceMin)
                        editor.putFloat("global_price_max", priceMax)

                        // Update individual app keys for backward compatibility
                        listOf("rapido", "ola", "uber", "azhai", "porter", "nammayatri").forEach { id ->
                            editor.putFloat("pickup_min_$id", pickupMin)
                            editor.putFloat("pickup_max_$id", pickupMax)
                            editor.putFloat("drop_min_$id", dropMin)
                            editor.putFloat("drop_max_$id", dropMax)
                            editor.putFloat("price_min_$id", priceMin)
                            editor.putFloat("price_max_$id", priceMax)
                        }
                        editor.apply()
                        android.util.Log.d("SikkithuApp", "[GlobalFilters] Saved -> Pickup: ${pickupMin}..${pickupMax}km, Drop: ${dropMin}..${dropMax}km, Price: ₹${priceMin}..₹${priceMax} (Synced to Rapido, Ola, Uber)")
                        result.success(true)
                    }

                    "syncAcceptedTrips" -> {

                        val accepted = call.argument<Int>("accepted") ?: 0

                        prefs.edit().putInt("totalAccepted", accepted).apply()

                        result.success(null)

                    }


                    "setAppPurchased" -> {
                        val purchased = call.argument<Boolean>("purchased") ?: true
                        prefs.edit().putBoolean("isAppPurchased", purchased).apply()
                        result.success(null)
                    }

                    "setSubscriptionState" -> {
                        val active = call.argument<Boolean>("active") ?: false
                        val isFreeByAdmin = call.argument<Boolean>("isFreeByAdmin") ?: false
                        val expiryMs = (call.argument<Number>("expiryTimestampMs"))?.toLong() ?: 0L
                        prefs.edit()
                            .putBoolean("isAppPurchased", active)
                            .putBoolean("isFreeByAdmin", isFreeByAdmin)
                            .putLong("subscriptionExpiryMs", expiryMs)
                            .apply()
                        result.success(null)
                    }


                    "setSmartFareMode" -> {
                        val appId = call.argument<String>("appId") ?: ""
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        prefs.edit().putBoolean("${appId}_smartFareMode", enabled).apply()
                        result.success(null)
                    }

                    "pairAdb" -> {
                        val pairingPort = call.argument<Int>("pairingPort") ?: 0
                        val pairingCode = call.argument<String>("pairingCode") ?: ""
                        val connectPort = call.argument<Int>("connectPort") ?: pairingPort
                        AdbManager.pairAndConnect(this, pairingPort, pairingCode, connectPort) { success, msg ->
                            result.success(mapOf("success" to success, "message" to msg))
                        }
                    }


                    "connectAdbOnly" -> {
                        val connectPort = call.argument<Int>("connectPort") ?: 0
                        AdbManager.connectOnly(this, connectPort) { success, msg ->
                            result.success(mapOf("success" to success, "message" to msg))
                        }
                    }

                    "getAdbStatus" -> {
                        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                        val connected = AdbManager.isConnected
                        val port = AdbManager.connectPort
                        result.success(
                            mapOf(
                                "isConnected" to connected,
                                "connectPort" to port,
                                "isTcpip5555" to AdbManager.isTcpip5555,
                                "hasSecureSettings" to AdbManager.isWriteSecureSettingsGranted(this),
                                "olaDevBypassEnabled" to prefs.getBoolean("ola_dev_bypass_enabled", false)
                            )
                        )
                    }

                    "testAdbTap" -> {
                        val x = (call.argument<Double>("x") ?: 500.0).toFloat()
                        val y = (call.argument<Double>("y") ?: 1000.0).toFloat()
                        AdbManager.tapAsync(x, y) { ok -> result.success(ok) }
                        return@setMethodCallHandler

                    }

                    "disconnectAdb" -> {
                        AdbManager.disconnect(this)
                        result.success(true)
                    }

                    "isWifiConnected" -> {
                        result.success(AdbAutoSetupController.isWifiConnected(this))
                    }

                    "openWifiSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_WIFI_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "startWifiAdbAutoSetup" -> {
                        val svc = CoreHelperService.instance
                        if (svc == null || !isAccessibilityServiceEnabled()) {
                            result.success(mapOf("started" to false, "reason" to "ACCESSIBILITY_OFF"))
                        } else if (!AdbAutoSetupController.isWifiConnected(this)) {
                            result.success(mapOf("started" to false, "reason" to "WIFI_OFF"))
                        } else {
                            val started = svc.startAdbAutoSetup()
                            result.success(mapOf("started" to started, "reason" to if (started) "OK" else "FAILED"))
                        }
                    }

                    "stopWifiAdbAutoSetup" -> {
                        CoreHelperService.instance?.stopAdbAutoSetup()
                        result.success(true)
                    }

                    "openDeveloperOptions" -> {
                        try {
                            val intent = android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS)
                            intent.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                val fallback = android.content.Intent(android.provider.Settings.ACTION_SETTINGS)
                                fallback.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(fallback)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }

                    "openDeviceInfoSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_DEVICE_INFO_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            try {
                                val fallback = Intent(Settings.ACTION_SETTINGS).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(fallback)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }

                    "getAdbPrerequisites" -> {
                        val isWifi = AdbAutoSetupController.isWifiConnected(this)
                        val isDevOptions = try {
                            Settings.Global.getInt(contentResolver, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0) == 1
                        } catch (_: Exception) { false }
                        val isUsbDebug = try {
                            Settings.Global.getInt(contentResolver, Settings.Global.ADB_ENABLED, 0) == 1
                        } catch (_: Exception) { false }
                        val isWirelessDebug = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            try {
                                Settings.Global.getInt(contentResolver, "adb_wifi_enabled", 0) == 1
                            } catch (_: Exception) { false }
                        } else {
                            false
                        }
                        val isAuthTimeoutDisabled = try {
                            Settings.Global.getLong(contentResolver, "adb_allowed_connection_time", 604800000L) == 0L
                        } catch (_: Exception) { false }

                        result.success(
                            mapOf(
                                "isWifiConnected" to isWifi,
                                "isDevOptionsEnabled" to isDevOptions,
                                "isUsbDebuggingEnabled" to isUsbDebug,
                                "isWirelessDebuggingEnabled" to isWirelessDebug,
                                "isAuthTimeoutDisabled" to isAuthTimeoutDisabled
                            )
                        )
                    }

                    "getOlaDevBypassStatus" -> {
                        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                        val isBypassEnabled = prefs.getBoolean("ola_dev_bypass_enabled", false)
                        val isDevOptionsActive = AdbManager.isDeveloperOptionsEnabled(this)
                        val hasPermission = AdbManager.isWriteSecureSettingsGranted(this)
                        result.success(
                            mapOf(
                                "isBypassEnabled" to isBypassEnabled,
                                "isDevOptionsActive" to isDevOptionsActive,
                                "hasPermission" to hasPermission
                            )
                        )
                    }

                    "setOlaDevBypass" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        val replied = java.util.concurrent.atomic.AtomicBoolean(false)
                        AdbManager.setDeveloperOptionsBypass(this, enabled) { res ->
                            runOnUiThread {
                                if (replied.compareAndSet(false, true)) {
                                    result.success(
                                        mapOf(
                                            "success" to res.success,
                                            "message" to res.message,
                                            "reasonCode" to res.reasonCode,
                                            "manufacturer" to res.manufacturer,
                                            "shellError" to res.shellError,
                                            "isDevOptionsActive" to res.isDevOptionsActive,
                                            "usedWifiFallback" to res.usedWifiFallback,
                                            "adbAlive" to res.adbAlive
                                        )
                                    )
                                }
                            }
                        }
                    }

                    "showNotification" -> {
                        val title = call.argument<String>("title") ?: "Sikkithu"
                        val message = call.argument<String>("message") ?: ""
                        val notifId = call.argument<Int>("id") ?: 1002
                        showAppNotification(title, message, notifId)
                        result.success(true)
                    }

                    "scheduleBlockEndNotification" -> {
                        val triggerAt = (call.argument<Number>("triggerAtMillis")?.toLong()) ?: 0L
                        val title = call.argument<String>("title") ?: "Sikkithu - 12hr Block Ended"
                        val message = call.argument<String>("message") ?: "Your block is removed and you can use the app now!"
                        scheduleBlockEndNotification(triggerAt, title, message)
                        result.success(true)
                    }

                    "cancelBlockEndNotification" -> {
                        cancelBlockEndNotification()
                        result.success(true)
                    }

                    "getAllAppStates" -> {
                        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                        val statesMap = mutableMapOf<String, Any>()
                        CoreHelperService.APP_CONFIGS.forEach { config ->
                            val appId = config.prefKeyEnabled.removePrefix("enabled_")
                            statesMap["${appId}_enabled"] = prefs.getBoolean(config.prefKeyEnabled, false)
                            statesMap["${appId}_location"] = prefs.getString(config.prefKeyLocation, "") ?: ""
                            statesMap["${appId}_pickup_min"] = prefs.getFloat("pickup_min_$appId", 0.0f).toDouble()
                            statesMap["${appId}_pickup_max"] = prefs.getFloat("pickup_max_$appId", 5.0f).toDouble()
                            statesMap["${appId}_drop_min"] = prefs.getFloat("drop_min_$appId", 0.0f).toDouble()
                            statesMap["${appId}_drop_max"] = prefs.getFloat("drop_max_$appId", 50.0f).toDouble()
                            statesMap["${appId}_price_min"] = prefs.getFloat("price_min_$appId", 0.0f).toDouble()
                            statesMap["${appId}_price_max"] = prefs.getFloat("price_max_$appId", 1500.0f).toDouble()
                            statesMap["${appId}_smartFareMode"] = prefs.getBoolean("${appId}_smartFareMode", false)
                        }
                        statesMap["totalAccepted"] = prefs.getInt("totalAccepted", 0)
                        statesMap["totalSkipped"] = prefs.getInt("totalSkipped", 0)
                        statesMap["totalEarnings"] = prefs.getFloat("totalEarnings", 0.0f).toDouble()
                        statesMap["isHUDEnabled"] = prefs.getBoolean("isHUDEnabled", true)
                        statesMap["auto_decline_enabled"] = prefs.getBoolean("auto_decline_enabled", false)
                        statesMap["avoid_drop_enabled"] = prefs.getBoolean("avoid_drop_enabled", false)
                        statesMap["avoid_drop_locations"] = prefs.getString("avoid_drop_locations", "[]") ?: "[]"
                        statesMap["hasSecureSettings"] = AdbManager.isWriteSecureSettingsGranted(this)
                        statesMap["isAdbConnected"] = AdbManager.isConnected
                        statesMap["isTcpip5555"] = AdbManager.isTcpip5555
                        statesMap["ola_dev_bypass_enabled"] = prefs.getBoolean("ola_dev_bypass_enabled", false)
                        statesMap["locationProfiles"] = prefs.getString("locationProfiles", "[]") ?: "[]"
                        statesMap["ride_history"] = prefs.getString("ride_history", "[]") ?: "[]"

                        // Global Filters
                        val defaultPickupMin = prefs.getFloat("pickup_min_rapido", 0.0f)
                        val defaultPickupMax = prefs.getFloat("pickup_max_rapido", 5.0f)
                        val defaultDropMin = prefs.getFloat("drop_min_rapido", 0.0f)
                        val defaultDropMax = prefs.getFloat("drop_max_rapido", 50.0f)
                        val defaultPriceMin = prefs.getFloat("price_min_rapido", 0.0f)
                        val defaultPriceMax = prefs.getFloat("price_max_rapido", 1500.0f)

                        statesMap["global_pickup_min"] = prefs.getFloat("global_pickup_min", defaultPickupMin).toDouble()
                        statesMap["global_pickup_max"] = prefs.getFloat("global_pickup_max", defaultPickupMax).toDouble()
                        statesMap["global_drop_min"] = prefs.getFloat("global_drop_min", defaultDropMin).toDouble()
                        statesMap["global_drop_max"] = prefs.getFloat("global_drop_max", defaultDropMax).toDouble()
                        statesMap["global_price_min"] = prefs.getFloat("global_price_min", defaultPriceMin).toDouble()
                        statesMap["global_price_max"] = prefs.getFloat("global_price_max", defaultPriceMax).toDouble()
                        statesMap["rapido_click_delay"] = prefs.getLong("rapido_click_delay", 50L)
                        result.success(statesMap)
                    }

                    "getRideHistory" -> {
                        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                        val historyStr = prefs.getString("ride_history", "[]") ?: "[]"
                        result.success(historyStr)
                    }

                    "clearRideHistory" -> {
                        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                        prefs.edit()
                            .putString("ride_history", "[]")
                            .putInt("totalAccepted", 0)
                            .putInt("totalSkipped", 0)
                            .putFloat("totalEarnings", 0.0f)
                            .apply()
                        CoreHelperService.instance?.clearHistory()
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }

        CoreHelperService.onRideAccepted = { appName, location, fare ->
            runOnUiThread {
                MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
                    .invokeMethod("onRideAccepted", mapOf("appName" to appName, "location" to location, "fare" to fare))
            }
        }
        CoreHelperService.onRideSkipped = { appName, location ->
            runOnUiThread {
                MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
                    .invokeMethod("onRideSkipped", mapOf("appName" to appName, "location" to location))
            }
        }
        CoreHelperService.onRideDetected = { appName, info ->
            runOnUiThread {
                MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
                    .invokeMethod("onRideDetected", mapOf("appName" to appName, "info" to info))
            }
        }
        CoreHelperService.onRideEvent = { rideMap ->
            runOnUiThread {
                MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
                    .invokeMethod("onRideEvent", rideMap)
            }
        }
        CoreHelperService.onAdbAutoSetupUpdate = { updateMap ->
            runOnUiThread {
                MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
                    .invokeMethod("onAdbAutoSetupUpdate", updateMap)
            }
        }

        requestNotificationPermissionIfNeeded()
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 101)



            }
        }
    }

    private fun buildActiveAppsText(): String {
        val active = CoreHelperService.APP_CONFIGS.filter {
            prefs.getBoolean(it.prefKeyEnabled, false)
        }.map { it.displayName }
        return if (active.isEmpty()) "No apps enabled"
        else "Watching: ${active.joinToString(" • ")}"
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        val enabled = Settings.Secure.getString(
            contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        return enabled.contains("CoreHelperService", ignoreCase = true)
    }

    private fun setAccessibilityServiceEnabledDirect(enable: Boolean): Boolean {
        return try {
            val myComponent = android.content.ComponentName(this, CoreHelperService::class.java).flattenToString()
            val current = Settings.Secure.getString(
                contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: ""

            val services = current.split(":")
                .map { it.trim() }
                .filter { it.isNotEmpty() && !it.equals(myComponent, ignoreCase = true) && !it.contains("CoreHelperService", ignoreCase = true) }
                .toMutableList()

            if (enable) {
                services.add(myComponent)
            }

            val updated = services.joinToString(":")
            Settings.Secure.putString(
                contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
                updated
            )
            Settings.Secure.putInt(
                contentResolver,
                Settings.Secure.ACCESSIBILITY_ENABLED,
                if (services.isNotEmpty()) 1 else 0
            )
            true
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "Failed to toggle accessibility directly: ${e.message}")
            false
        }
    }

    private fun setSystemAnimationsDisabled(disable: Boolean, result: MethodChannel.Result) {
        val targetScaleFloat = if (disable) 0f else 1.0f
        val targetScaleStr = if (disable) "0" else "1"

        if (AdbManager.isWriteSecureSettingsGranted(this)) {
            val ok = try {
                Settings.Global.putFloat(contentResolver, Settings.Global.WINDOW_ANIMATION_SCALE, targetScaleFloat)
                Settings.Global.putFloat(contentResolver, Settings.Global.TRANSITION_ANIMATION_SCALE, targetScaleFloat)
                Settings.Global.putFloat(contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, targetScaleFloat)
                areAnimationsDisabled() == disable
            } catch (e: Exception) {
                android.util.Log.w("MainActivity", "Direct animation scale update error: ${e.message}")
                false
            }
            result.success(
                mapOf(
                    "success" to ok,
                    "method" to "direct",
                    "areAnimationsDisabled" to areAnimationsDisabled()
                )
            )
        } else if (AdbManager.isConnected) {
            Thread {
                val cmd = "settings put global window_animation_scale $targetScaleStr; " +
                    "settings put global transition_animation_scale $targetScaleStr; " +
                    "settings put global animator_duration_scale $targetScaleStr"
                val shellOk = AdbManager.executeShell(cmd)
                val disabledNow = areAnimationsDisabled()
                runOnUiThread {
                    result.success(
                        mapOf(
                            "success" to (shellOk && disabledNow == disable),
                            "method" to "adb",
                            "areAnimationsDisabled" to disabledNow
                        )
                    )
                }
            }.start()
        } else {
            result.success(
                mapOf(
                    "success" to false,
                    "method" to "manual",
                    "areAnimationsDisabled" to areAnimationsDisabled()
                )
            )
        }
    }

    private fun areAnimationsDisabled(): Boolean {
        return try {
            val w = Settings.Global.getFloat(contentResolver, Settings.Global.WINDOW_ANIMATION_SCALE, 1.0f)
            val t = Settings.Global.getFloat(contentResolver, Settings.Global.TRANSITION_ANIMATION_SCALE, 1.0f)
            val a = Settings.Global.getFloat(contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1.0f)
            w <= 0.0f && t <= 0.0f && a <= 0.0f
        } catch (_: Exception) {
            false
        }
    }

    private fun isBatteryOptimizationDisabled(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            pm.isIgnoringBatteryOptimizations(packageName)
        } else {
            true
        }
    }

    private fun isOverlayPermissionGranted(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(this)
        } else {
            true
        }
    }

    private fun isNotificationPermissionGranted(): Boolean {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val areEnabled = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            nm.areNotificationsEnabled()
        } else {
            true
        }
        val runtimeGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
        return areEnabled && runtimeGranted
    }

    private fun showAppNotification(title: String, message: String, notifId: Int) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = BlockNotificationReceiver.CHANNEL_ID
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                BlockNotificationReceiver.CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Alerts for block removal and rewards"
                enableVibration(true)
                enableLights(true)
                lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
                setBypassDnd(true)
            }
            nm.createNotificationChannel(channel)
        }

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            notifId,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(message)
            .setStyle(NotificationCompat.BigTextStyle().bigText(message))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        try {
            nm.notify(notifId, notification)
            Log.d("MainActivity", "[Notification] Successfully posted notification id=$notifId title=$title")
        } catch (e: Exception) {
            Log.e("MainActivity", "[Notification] Failed to post notification id=$notifId", e)
        }
    }

    private fun scheduleBlockEndNotification(triggerAtMillis: Long, title: String, message: String) {
        if (triggerAtMillis <= System.currentTimeMillis()) return
        val intent = Intent(this, BlockNotificationReceiver::class.java).apply {
            putExtra("title", title)
            putExtra("message", message)
            putExtra("id", BlockNotificationReceiver.NOTIFICATION_ID)
        }
        val pi = PendingIntent.getBroadcast(
            this,
            BlockNotificationReceiver.NOTIFICATION_ID,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            }
        } catch (e: SecurityException) {
            am.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        }
    }

    private fun cancelBlockEndNotification() {
        val intent = Intent(this, BlockNotificationReceiver::class.java)
        val pi = PendingIntent.getBroadcast(
            this,
            BlockNotificationReceiver.NOTIFICATION_ID,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(pi)
    }
}
