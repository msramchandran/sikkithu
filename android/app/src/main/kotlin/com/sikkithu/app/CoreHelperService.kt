package com.sikkithu.app



import android.accessibilityservice.AccessibilityService

import android.accessibilityservice.AccessibilityServiceInfo

import android.app.Notification

import android.app.NotificationChannel

import android.app.NotificationManager

import android.app.PendingIntent

import android.content.Context

import android.content.Intent

import android.os.Build

import android.os.VibrationEffect

import android.os.Vibrator

import android.os.VibratorManager

import android.util.Log

import android.view.Gravity

import android.view.WindowManager

import android.widget.TextView

import android.widget.Toast

import android.widget.LinearLayout

import android.view.View

import android.view.MotionEvent

import android.graphics.Typeface

import android.graphics.drawable.GradientDrawable

import android.graphics.Color

import android.os.Handler

import android.os.Looper

import android.view.accessibility.AccessibilityEvent

import android.view.accessibility.AccessibilityNodeInfo

import androidx.core.app.NotificationCompat
import android.graphics.Bitmap
import android.graphics.ColorSpace
import android.view.Display
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.Executors
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions



// ─── App Config ───────────────────────────────────────────────────────────────

data class AppConfig(

    val packageName: String,

    val displayName: String,

    val acceptButtonKeywords: List<String>, // keywords to find accept button

    val prefKeyEnabled: String,

    val prefKeyLocation: String

)



class CoreHelperService : AccessibilityService() {



    companion object {

        private const val TAG = "SikkithuApp"
        private const val UBER_DEBUG_TAG = "UBER_DEBUG"
        private const val RAPIDO_DEBUG_TAG = "RAPIDO_DEBUG"
        private const val NAMMA_YATRI_DEBUG_TAG = "NAMMA_YATRI_DEBUG"
        private const val NAMMA_YATRI_PKG = "in.juspay.nammayatripartner"
        private const val UBER_LOG_THROTTLE_MS = 1500L
        private const val UBER_OCR_THROTTLE_MS = 900L
        private const val NAMMA_YATRI_LOG_THROTTLE_MS = 1500L

        const val PREFS_NAME = "SikkithuPrefs"

        const val KEY_TOTAL_ACCEPTED = "totalAccepted"

        private const val COOLDOWN_MS = 4000L

        private const val NOTIFICATION_ID = 1001

        private const val CHANNEL_ID = "sikkithu_service_channel"



        // ── All 4 App Configurations ──────────────────────────────────────────

        val APP_CONFIGS = listOf(

            AppConfig(

                packageName = "com.rapido.rider",

                displayName = "Rapido",

                // Yellow "Accept" button

                acceptButtonKeywords = listOf("accept", "ಸ್ವೀಕರಿಸಿ", "ಸ್ವೀಕರಿಸು", "ಒಪ್ಪಿಕೊಳ್ಳಿ"),

                prefKeyEnabled = "enabled_rapido",

                prefKeyLocation = "location_rapido"

            ),

            AppConfig(

                packageName = "com.ubercab.driver",

                displayName = "Uber",

                // Black "Match" / "Confirm" / "Accept" button

                acceptButtonKeywords = listOf("match", "confirm", "accept", "tap to accept","I'm intersted"),

                prefKeyEnabled = "enabled_uber",

                prefKeyLocation = "location_uber"

            ),

            AppConfig(

                packageName = "com.azhai.partner",

                displayName = "Azhai Partner",

                // Golden "ACCEPT ORDER" button (as seen in screenshot)

                acceptButtonKeywords = listOf("accept order", "accept"),

                prefKeyEnabled = "enabled_azhai",

                prefKeyLocation = "location_azhai"

            ),

            AppConfig(

                packageName = "com.olacabs.oladriver",

                displayName = "OLA",

                // Dark grey "Accept in 5" countdown button - number changes so use "accept in"

                acceptButtonKeywords = listOf("accept in", "accept", "ಸ್ವೀಕರಿಸಿ", "ಸ್ವೀಕರಿಸು", "ಒಪ್ಪಿಕೊಳ್ಳಿ"),

                prefKeyEnabled = "enabled_ola",

                prefKeyLocation = "location_ola"

            ),

            AppConfig(

                packageName = "com.zomato.delivery",

                displayName = "Zomato",

                // "Swipe to accept" slider button

                acceptButtonKeywords = listOf("swipe to accept", "swipe", "accept"),

                prefKeyEnabled = "enabled_zomato",

                prefKeyLocation = "location_zomato"

            ),

            AppConfig(

                packageName = "com.theporter.android.driverapp",

                displayName = "Porter",

                // Blue pill slider with >> handle and "Accept in 3s/2s/1s" countdown

                acceptButtonKeywords = listOf("accept in", "slide to accept", "swipe to accept", "accept"),

                prefKeyEnabled = "enabled_porter",

                prefKeyLocation = "location_porter"

            ),

            AppConfig(

                packageName = NAMMA_YATRI_PKG,

                displayName = "Namma Yatri",

                // Bottom green "Accept" button (EN + KN)

                acceptButtonKeywords = listOf("accept", "ಸ್ವೀಕರಿಸಿ", "ಸ್ವೀಕರಿಸು", "ಒಪ್ಪಿಕೊಳ್ಳಿ"),

                prefKeyEnabled = "enabled_nammayatri",

                prefKeyLocation = "location_nammayatri"

            )

        )



        var instance: CoreHelperService? = null

        var onRideAccepted: ((String, String, Double) -> Unit)? = null

        var onRideSkipped: ((String, String) -> Unit)? = null

        var onRideDetected: ((String, String) -> Unit)? = null
        var onRideEvent: ((Map<String, Any>) -> Unit)? = null
        var onAdbAutoSetupUpdate: ((Map<String, Any>) -> Unit)? = null

        private val WHITESPACE_REGEX = Regex("\\s+")

        // Strict exact-match sets (EN + KN) for vehicle/service category badges
        private val RAPIDO_SKIPPED_VEHICLE_KEYWORDS = setOf(
            // Auto (EN)
            "auto", "auto priority", "auto share", "auto parcel", "auto pet", "auto boost","go to",
            "auto extra duty", "auto extra-duty", "extra duty","auto xtra-duty","xtra duty","auto xtra duty","missed",
            "rapido auto", "rapido priority", "rapido parcel", "priority", "parcel",
            // Auto (KN)
            "ಆಟೋ", "ಆಟೋ ಪ್ರಿಯಾರಿಟಿ", "ಆಟೋ ಪಾರ್ಸೆಲ್", "ಆಟೋ ಶೇರ್",
            "ಆಟೋ ಎಕ್ಸ್‌ಟ್ರಾ ಡ್ಯೂಟಿ", "ಆಟೋ ಎಕ್ಸ್ಟ್ರಾ ಡ್ಯೂಟಿ", "ಎಕ್ಸ್‌ಟ್ರಾ ಡ್ಯೂಟಿ", "ಎಕ್ಸ್ಟ್ರಾ ಡ್ಯೂಟಿ",
            "ಪ್ರಿಯಾರಿಟಿ", "ಪಾರ್ಸೆಲ್", "ರಾಪಿಡೋ ಆಟೋ",
            // Cab (EN)
            "cab", "cab economy", "cab priority", "cab premium", "cab xl",
            "cab non ac", "cab non-ac", "cab ac", "cab sedan", "cab suv",
            "cab intercity", "cab outstation", "cab rental", "cab airport",
            "cab economy airport", "cab pet", "non ac", "non-ac", "ac",
            // Cab (KN)
            "ಕ್ಯಾಬ್", "ಕ್ಯಾಬ್ ಎಕಾನಮಿ", "ಕ್ಯಾಬ್ ಪ್ರಿಯಾರಿಟಿ", "ಕ್ಯಾಬ್ ಪ್ರೀಮಿಯಂ", "ಕ್ಯಾಬ್ ಎಕ್ಸ್‌ಎಲ್",
            "ಕ್ಯಾಬ್ ಇಂಟರ್‌ಸಿಟಿ", "ಕ್ಯಾಬ್ ಔಟ್‌ಸ್ಟೇಷನ್", "ಕ್ಯಾಬ್ ರೆಂಟಲ್", "ಕ್ಯಾಬ್ ಏರ್‌ಪೋರ್ಟ್",
            // Bike / UI noise (EN/KN)
            "bike", "bike taxi", "bike boost", "bike pink", "rapido bike","scooty","rapido scooty","",
            "ಬೈಕ್", "ಬೈಕ್ ಟ್ಯಾಕ್ಸಿ", "ರಾಪಿಡೋ ಬೈಕ್", "ಗೋ ಟು"
        )

        private val OLA_SKIPPED_VEHICLE_KEYWORDS = setOf(
            // Auto (EN)
            "auto", "ola auto", "auto priority", "auto parcel", "share auto","auto economy",
            // Auto (KN)
            "ಆಟೋ", "ಓಲಾ ಆಟೋ", "ಆಟೋ ಪ್ರಿಯಾರಿಟಿ", "ಆಟೋ ಪಾರ್ಸೆಲ್",
            // Cab (EN)
            "mini", "prime", "prime sedan", "prime suv", "prime plus", "prime play",
            "book any", "lux", "sedan", "suv", "cab", "rental", "rentals",
            "outstation", "intercity", "ola mini", "ola prime", "ola cab",
            // Cab (KN)
            "ಮಿನಿ", "ಪ್ರೈಮ್", "ಪ್ರೈಮ್ ಸೆಡಾನ್", "ಪ್ರೈಮ್ ಎಸ್‌ಯುವಿ", "ಸೆಡಾನ್", "ಎಸ್‌ಯುವಿ",
            "ಕ್ಯಾಬ್", "ರೆಂಟಲ್", "ಔಟ್‌ಸ್ಟೇಷನ್", "ಇಂಟರ್‌ಸಿಟಿ", "ಓಲಾ ಕ್ಯಾಬ್",
            // Bike / Parcel (EN/KN)
            "bike", "ola bike", "parcel", "ola parcel",
            "ಬೈಕ್", "ಓಲಾ ಬೈಕ್", "ಪಾರ್ಸೆಲ್"
        )

        private val NAMMA_YATRI_SKIPPED_VEHICLE_KEYWORDS = setOf(
            // Auto / Cab / Bike / Parcel badges (EN)
            "auto", "auto rickshaw", "cab", "mini", "sedan", "suv", "hatchback",
            "xl", "ac cab", "non ac", "non-ac", "bike", "parcel", "priority",
            "namma yatri", "heritage auto", "eco cab", "comfy cab",
            // Auto / Cab / Bike / Parcel badges (KN)
            "ಆಟೋ", "ಕ್ಯಾಬ್", "ಮಿನಿ", "ಸೆಡಾನ್", "ಎಸ್‌ಯುವಿ", "ಬೈಕ್",
            "ಪಾರ್ಸೆಲ್", "ಪ್ರಿಯಾರಿಟಿ", "ನಮ್ಮ ಯಾತ್ರಿ"
        )

        private fun normalizeVehicleCategoryText(text: String): String =
            text.trim().replace(WHITESPACE_REGEX, " ").lowercase(Locale.ROOT)

        private fun formatUnicodeCodePoints(text: String): String {
            val parts = ArrayList<String>(text.length)
            var i = 0
            while (i < text.length) {
                val cp = Character.codePointAt(text, i)
                parts.add(String.format(Locale.ROOT, "U+%04X", cp))
                i += Character.charCount(cp)
            }
            return parts.joinToString(",")
        }

    }



    fun clearHistory() {

        lastSavedRides.clear()

    }



    // Per-app cooldown tracker
    private val cooldowns = mutableMapOf<String, Long>()
    private val declineCooldowns = mutableMapOf<String, Long>()
    private val lastDetectTimes = mutableMapOf<String, Long>()

    // Reusable Handler for humanized delayed clicks (avoids blocking onAccessibilityEvent thread)
    private val rapidoClickHandler = Handler(android.os.Looper.getMainLooper())

    // Uber On-Device ML Kit OCR
    private val textRecognizer by lazy {
        TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
    }
    private val ocrExecutor = Executors.newSingleThreadExecutor()
    private val isUberOcrRunning = AtomicBoolean(false)
    @Volatile private var lastUberEventLogMs = 0L
    @Volatile private var lastUberSkipLogMs = 0L
    @Volatile private var lastUberDumpLogMs = 0L
    @Volatile private var lastUberOverlayLogMs = 0L
    @Volatile private var lastUberOcrScanMs = 0L
    @Volatile private var lastNammaYatriEventLogMs = 0L
    @Volatile private var lastNammaYatriSkipLogMs = 0L
    @Volatile private var lastNammaYatriDumpLogMs = 0L

    private fun shouldLogUber(now: Long, lastMs: Long): Boolean = (now - lastMs) >= UBER_LOG_THROTTLE_MS
    private fun shouldLogNammaYatri(now: Long, lastMs: Long): Boolean = (now - lastMs) >= NAMMA_YATRI_LOG_THROTTLE_MS
    private val adbAutoSetupController by lazy { AdbAutoSetupController(this) }

    fun startAdbAutoSetup(): Boolean = adbAutoSetupController.start()
    fun stopAdbAutoSetup() = adbAutoSetupController.stopByUser()



    // ─────────────────────────────────────────────────────────────────────────

    // Service Lifecycle

    // ─────────────────────────────────────────────────────────────────────────

    

    private var windowManager: WindowManager? = null

    private var hudContainer: LinearLayout? = null

    private var hudStatusText: TextView? = null

    private var isHudAttached = false

    private var cropBoxOverlayLayout: android.widget.FrameLayout? = null



    override fun onServiceConnected() {
        super.onServiceConnected()
        try {
            instance = this
            Log.d(TAG, "✅ AutoClickService Connected — monitoring ${APP_CONFIGS.size} apps")

            // 1. Safely update existing serviceInfo WITHOUT wiping XML capabilities
            try {
                val existingInfo = this.serviceInfo
                if (existingInfo != null) {
                    existingInfo.packageNames = null // Monitor all target apps
                    this.serviceInfo = existingInfo
                }
            } catch (t: Throwable) {
                Log.w(TAG, "Failed updating serviceInfo: ${t.message}")
            }

            // 2. Safe notification channel & notification
            try {
                createNotificationChannel()
                updateNotification(" Currently Accessibility is:use bank apps please turn off   ")
            } catch (t: Throwable) {
                Log.w(TAG, "Initial notification notice: ${t.message}")
            }

            // 3. Safe AdbManager init
            try {
                AdbManager.init(this)
            } catch (t: Throwable) {
                Log.w(TAG, "AdbManager init notice: ${t.message}")
            }

            // 4. Safe HUD init with post-delay to ensure window token is valid
            Handler(Looper.getMainLooper()).postDelayed({
                try {
                    initHUD()
                } catch (t: Throwable) {
                    Log.e(TAG, "HUD init error: ${t.message}")
                }
            }, 500L)

        } catch (t: Throwable) {
            Log.e(TAG, "FATAL error prevented in onServiceConnected: ${t.message}", t)
        }
    }



    override fun onDestroy() {
        super.onDestroy()
        instance = null

        try {
            adbAutoSetupController.destroy()
        } catch (e: Exception) {}

        try {
            ocrExecutor.shutdown()
        } catch (e: Exception) {}

        try {
            textRecognizer.close()
        } catch (e: Exception) {}

        try {
            if (isHudAttached) {
                hudContainer?.let { windowManager?.removeView(it) }
                isHudAttached = false
            }
        } catch (e: Exception) {
            Log.e(TAG, "Remove HUD error: ${e.message}")
        }
    }



    override fun onInterrupt() {}



    // ─────────────────────────────────────────────────────────────────────────

    // Floating HUD (Overlay with Live Status & OFF Accessibility Button)

    // ─────────────────────────────────────────────────────────────────────────



    private fun initHUD() {

        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager



        // Outer Container Pill (Completely transparent so it never casts a black overlay over rides)
        hudContainer = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setBackgroundColor(Color.TRANSPARENT)
            setPadding(4, 4, 4, 4)
        }

        // 1. Live Status Text View (Left side)
        val screenW = resources.displayMetrics.widthPixels
        hudStatusText = TextView(this).apply {
            text = "🧭 Sikkithu"
            setTextColor(Color.WHITE)
            textSize = 12f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            maxLines = 2
            ellipsize = android.text.TextUtils.TruncateAt.END
            maxWidth = (screenW * 0.72f).toInt()
            setPadding(18, 10, 18, 10)
            val stBg = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = 24f
                setColor(Color.parseColor("#88000000"))
            }
            background = stBg
        }

        val statusParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        )

        hudContainer?.addView(hudStatusText, statusParams)



        val params = WindowManager.LayoutParams(

            WindowManager.LayoutParams.WRAP_CONTENT,

            WindowManager.LayoutParams.WRAP_CONTENT,

            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,

            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or

                    WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or

                    WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,

            android.graphics.PixelFormat.TRANSLUCENT

        ).apply {

            gravity = Gravity.TOP or Gravity.START

            val screenW = resources.displayMetrics.widthPixels

            x = (screenW / 2) - 180

            y = 60

        }



        // Center HUD horizontally once measured

        hudContainer?.post {

            try {
                if (!isHudAttached) return@post

                val screenW = resources.displayMetrics.widthPixels

                val hudW = hudContainer?.width ?: 0

                if (hudW > 0) {

                    params.x = ((screenW - hudW) / 2).coerceAtLeast(12)

                    windowManager?.updateViewLayout(hudContainer, params)

                }

            } catch (t: Throwable) {}

        }



        // Touch & Drag on Status Text with strict screen boundary clamping

        var initialX = 0

        var initialY = 0

        var initialTouchX = 0f

        var initialTouchY = 0f

        var isDragging = false



        hudStatusText?.setOnTouchListener { view, event ->

            when (event.action) {

                MotionEvent.ACTION_DOWN -> {

                    initialX = params.x

                    initialY = params.y

                    initialTouchX = event.rawX

                    initialTouchY = event.rawY

                    isDragging = false

                    true

                }

                MotionEvent.ACTION_MOVE -> {

                    val dx = (event.rawX - initialTouchX).toInt()

                    val dy = (event.rawY - initialTouchY).toInt()

                    if (Math.abs(dx) > 6 || Math.abs(dy) > 6) {

                        isDragging = true



                        val dm = resources.displayMetrics

                        val screenW = dm.widthPixels

                        val screenH = dm.heightPixels

                        val hudW = hudContainer?.width ?: 0

                        val hudH = hudContainer?.height ?: 0



                        val minX = 12

                        val maxX = (screenW - hudW - 12).coerceAtLeast(minX)



                        val minY = 50 // Safe margin below status bar / camera notch

                        val maxY = (screenH - hudH - 120).coerceAtLeast(minY) // Safe margin above navigation bar



                        params.x = (initialX + dx).coerceIn(minX, maxX)

                        params.y = (initialY + dy).coerceIn(minY, maxY)



                        try {

                            windowManager?.updateViewLayout(hudContainer, params)

                        } catch (e: Exception) {}

                    }

                    true

                }

                MotionEvent.ACTION_UP -> {

                    if (!isDragging) {

                        Toast.makeText(

                            this@CoreHelperService,

                            "🧭 Sikkithu ಕಾರ್ಯನಿರ್ವಹಿಸುತ್ತಿದೆ.",

                            Toast.LENGTH_SHORT

                        ).show()

                    }

                    true

                }

                else -> false

            }

        }



        try {

            windowManager?.addView(hudContainer, params)

            hudContainer?.visibility = View.GONE

            isHudAttached = true

        } catch (t: Throwable) {

            isHudAttached = false

            Log.e(TAG, "HUD init error: ${t.message}")

        }

    }



    private var hudLockedUntil = 0L

    private fun updateHUD(
        statusText: String,
        bgColorHex: String = "#88000000",
        isVisible: Boolean = true,
        lockDurationMs: Long = 0L
    ) {
        if (!isHudAttached) return
        val now = System.currentTimeMillis()
        if (lockDurationMs > 0L) {
            hudLockedUntil = now + lockDurationMs
        } else if (now < hudLockedUntil) {
            // A priority alert (Skip / Accepted) is currently on screen — do not overwrite it!
            return
        }

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val isHUDEnabled = prefs.getBoolean("isHUDEnabled", true)
        val finalVisibility = if (isHUDEnabled) isVisible else false

        Handler(Looper.getMainLooper()).post {
            hudStatusText?.apply {
                text = statusText
                try {
                    val stBg = GradientDrawable().apply {
                        shape = GradientDrawable.RECTANGLE
                        cornerRadius = 24f
                        setColor(Color.parseColor(bgColorHex))
                    }
                    background = stBg
                } catch (e: Exception) {}
            }
            hudContainer?.visibility = if (finalVisibility) View.VISIBLE else View.GONE

            // If HUD text expanded, clamp so it doesn't push past right screen edge
            hudContainer?.post {
                try {
                    if (!isHudAttached) return@post
                    val lp = hudContainer?.layoutParams as? WindowManager.LayoutParams
                    if (lp != null && hudContainer?.visibility == View.VISIBLE) {
                        val screenW = resources.displayMetrics.widthPixels
                        val hudW = hudContainer?.width ?: 0
                        val maxX = (screenW - hudW - 12).coerceAtLeast(12)
                        if (lp.x > maxX) {
                            lp.x = maxX
                            windowManager?.updateViewLayout(hudContainer, lp)
                        }
                    }
                } catch (t: Throwable) {}
            }
        }
    }

    fun setHUDVisibility(enabled: Boolean) {
        if (!isHudAttached) return
        if (enabled) {
            showInitialActiveHUD()
        } else {
            Handler(Looper.getMainLooper()).post {
                hudContainer?.visibility = View.GONE
            }
        }
    }

    fun showInitialActiveHUD() {
        if (!isHudAttached) return
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val isHUDEnabled = prefs.getBoolean("isHUDEnabled", true)
        if (!isHUDEnabled) {
            Handler(Looper.getMainLooper()).post {
                hudContainer?.visibility = View.GONE
            }
            return
        }

        val activeConfigs = APP_CONFIGS.filter { prefs.getBoolean(it.prefKeyEnabled, false) }
        if (activeConfigs.isNotEmpty()) {
            val names = activeConfigs.joinToString(", ") { it.displayName }
            val isSmartFare = activeConfigs.any { prefs.getBoolean("${it.prefKeyEnabled.removePrefix("enabled_")}_smartFareMode", false) }
            val status = if (isSmartFare) "⚡ $names Smart Fare" else "🟢 $names Monitoring"
            val color = if (isSmartFare) "#882979FF" else "#8800C853"
            updateHUD(status, color, isVisible = true)
        } else {
            Handler(Looper.getMainLooper()).post {
                hudContainer?.visibility = View.GONE
            }
        }
    }



    // ─────────────────────────────────────────────────────────────────────────

    // Main Event Handler

    // ─────────────────────────────────────────────────────────────────────────



    private var lastOlaBypassCheckTime = 0L
    private var lastDebugBypassSkipLogTime = 0L

    private fun checkAndApplyOlaDevBypass() {
        val now = System.currentTimeMillis()
        if (AdbManager.isDebugBuild(this)) {
            if (now - lastDebugBypassSkipLogTime >= 10000L) {
                lastDebugBypassSkipLogTime = now
                Log.d(TAG, "Debug build detected — skipping silent Ola Developer Option auto-bypass")
            }
            return
        }
        if (now - lastOlaBypassCheckTime < 2500L) return
        lastOlaBypassCheckTime = now

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val bypassActive = prefs.getBoolean("ola_dev_bypass_enabled", true)
        if (bypassActive && AdbManager.isDeveloperOptionsEnabled(this)) {
            Log.d(TAG, "Ola active with Developer Options enabled -> Auto-hiding for bypass")
            AdbManager.setDeveloperOptionsBypass(this, hideDevOptions = true)
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent) {
        try {
            if (adbAutoSetupController.isActive) {
                adbAutoSetupController.onAccessibilityEvent(event)
                return
            }

            val pkg = event.packageName?.toString() ?: return

        // Auto-silence Developer Options check if Ola is open
        if (pkg == "com.olacabs.oladriver") {
            checkAndApplyOlaDevBypass()
        }



        // Find which app this event belongs to

        val appConfig = APP_CONFIGS.find { it.packageName == pkg }

        if (appConfig == null) {

            // Outside-App Overlay checks (ignores Sikkithu self-events)
            if (pkg != packageName) {
                val nowOutside = System.currentTimeMillis()
                val p = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                checkAndTriggerUberOverlayOcr(pkg, nowOutside, p)
                checkAndTriggerNammaYatriOverlay(pkg, nowOutside, p)
            }

            // Keep HUD steady on screen — do NOT hide on non-target system events

            
            return

        }

        val isUberEvent = appConfig.packageName == "com.ubercab.driver"
        val isNammaYatriEvent = appConfig.packageName == NAMMA_YATRI_PKG
        val nowEventLog = System.currentTimeMillis()
        if (isUberEvent && shouldLogUber(nowEventLog, lastUberEventLogMs)) {
            lastUberEventLogMs = nowEventLog
            val winCount = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.LOLLIPOP) {
                windows?.size ?: -1
            } else -1
            Log.d(
                UBER_DEBUG_TAG,
                "EVENT pkg=$pkg type=${AccessibilityEvent.eventTypeToString(event.eventType)} windows=$winCount"
            )
        }

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        // Subscription / Admin Free Access Lock Check
        val isFreeByAdmin = prefs.getBoolean("isFreeByAdmin", false)
        val subscriptionExpiryMs = prefs.getLong("subscriptionExpiryMs", 0L)
        val isAppPurchased = prefs.getBoolean("isAppPurchased", false)
        val hasActiveSubscription = isFreeByAdmin ||
            (if (subscriptionExpiryMs > 0L) subscriptionExpiryMs > System.currentTimeMillis() else isAppPurchased)

        if (isNammaYatriEvent && shouldLogNammaYatri(nowEventLog, lastNammaYatriEventLogMs)) {
            lastNammaYatriEventLogMs = nowEventLog
            val winCount = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.LOLLIPOP) {
                try { windows?.size ?: -1 } catch (_: Exception) { -1 }
            } else -1
            val hasRoot = try {
                val activeRoot = rootInActiveWindow
                (activeRoot != null).also { activeRoot?.recycle() }
            } catch (_: Exception) { false }
            val nyEnabled = prefs.getBoolean(appConfig.prefKeyEnabled, false)
            Log.d(
                NAMMA_YATRI_DEBUG_TAG,
                "EVENT pkg=$pkg type=${AccessibilityEvent.eventTypeToString(event.eventType)} isEnabled=$nyEnabled hasActiveSub=$hasActiveSubscription hasRoot=$hasRoot windows=$winCount"
            )
        }

        if (!hasActiveSubscription) {
            if (isUberEvent && shouldLogUber(nowEventLog, lastUberSkipLogMs)) {
                lastUberSkipLogMs = nowEventLog
                Log.d(UBER_DEBUG_TAG, "SKIP_EARLY: no active subscription")
            }
            if (isNammaYatriEvent && shouldLogNammaYatri(nowEventLog, lastNammaYatriSkipLogMs)) {
                lastNammaYatriSkipLogMs = nowEventLog
                Log.d(NAMMA_YATRI_DEBUG_TAG, "SKIP_EARLY: no active subscription")
            }
            updateHUD("🔒 Subscribe to Continue", "#88E53935", true)
            return
        }

        // Check if this specific app's auto-click is enabled by user

        if (!prefs.getBoolean(appConfig.prefKeyEnabled, false)) {

            if (isUberEvent && shouldLogUber(nowEventLog, lastUberSkipLogMs)) {
                lastUberSkipLogMs = nowEventLog
                Log.d(UBER_DEBUG_TAG, "SKIP_EARLY: enabled_uber=false")
            }
            if (isNammaYatriEvent && shouldLogNammaYatri(nowEventLog, lastNammaYatriSkipLogMs)) {
                lastNammaYatriSkipLogMs = nowEventLog
                Log.d(NAMMA_YATRI_DEBUG_TAG, "SKIP_EARLY: enabled_nammayatri=false")
            }

            updateHUD("⏸ Disabled", "#88000000", true)

            return

        }



        // Get active location profiles (ONLY active saved profiles from global_active_locations)
        val globalLocationsStr = prefs.getString("global_active_locations", "") ?: ""
        val targetLocations = globalLocationsStr.split(",")
            .map { it.trim() }
            .filter { it.isNotEmpty() }



        val appId = appConfig.prefKeyEnabled.removePrefix("enabled_")
        val isSmartFareMode = prefs.getBoolean("${appId}_smartFareMode", false)

        if (!isSmartFareMode && targetLocations.isEmpty()) {
            if (isUberEvent && shouldLogUber(nowEventLog, lastUberSkipLogMs)) {
                lastUberSkipLogMs = nowEventLog
                Log.d(UBER_DEBUG_TAG, "SKIP_EARLY: no targetLocations and smartFare=false")
            }
            if (isNammaYatriEvent && shouldLogNammaYatri(nowEventLog, lastNammaYatriSkipLogMs)) {
                lastNammaYatriSkipLogMs = nowEventLog
                Log.d(NAMMA_YATRI_DEBUG_TAG, "SKIP_EARLY: no targetLocations and smartFare=false")
            }
            updateHUD("⚠️ No Location Set", "#88FF9800", true)
            return
        }

        // Autonomous Dynamic Crop: manual crop boxes are deprecated in favor of automatic bounds detection
        val cropRect: android.graphics.Rect? = null



        // Per-app cooldown check

        val now = System.currentTimeMillis()

        // Non-blocking Outside-App Overlay checks when another app is in foreground
        if (pkg != "com.ubercab.driver") {
            checkAndTriggerUberOverlayOcr(pkg, now, prefs)
        }
        if (pkg != NAMMA_YATRI_PKG) {
            checkAndTriggerNammaYatriOverlay(pkg, now, prefs)
        }

        val lastClick = cooldowns[pkg] ?: 0L

        if (now - lastClick < COOLDOWN_MS) {
            if (isUberEvent && shouldLogUber(now, lastUberSkipLogMs)) {
                lastUberSkipLogMs = now
                Log.d(UBER_DEBUG_TAG, "SKIP_EARLY: cooldown active (${now - lastClick}ms < ${COOLDOWN_MS}ms)")
            }
            if (isNammaYatriEvent && shouldLogNammaYatri(now, lastNammaYatriSkipLogMs)) {
                lastNammaYatriSkipLogMs = now
                Log.d(NAMMA_YATRI_DEBUG_TAG, "SKIP_EARLY: cooldown active (${now - lastClick}ms < ${COOLDOWN_MS}ms)")
            }
            return
        }



        // ── Scan ALL visible windows (not just the active one) ──────────────────

        // When user is on Earnings/Home page and a ride popup appears, that popup

        // is a SEPARATE window. rootInActiveWindow only sees the current page.

        // By scanning all windows we catch ride card popups from any page.

        val allRoots: List<AccessibilityNodeInfo> = if (isUberEvent) {
            val uberRoots = mutableListOf<AccessibilityNodeInfo>()
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.LOLLIPOP) {
                windows?.forEach { w ->
                    val r = try { w.root } catch (_: Exception) { null } ?: return@forEach
                    if (r.packageName?.toString() == "com.ubercab.driver") {
                        uberRoots.add(r)
                    } else {
                        try { r.recycle() } catch (_: Exception) {}
                    }
                }
            }
            if (uberRoots.isEmpty()) {
                val active = try { rootInActiveWindow } catch (_: Exception) { null }
                if (active != null) {
                    if (active.packageName?.toString() == "com.ubercab.driver") {
                        uberRoots.add(active)
                    } else {
                        try { active.recycle() } catch (_: Exception) {}
                    }
                }
            }
            if (uberRoots.isEmpty()) {
                val src = try { event.source } catch (_: Exception) { null }
                if (src != null) {
                    if (src.packageName?.toString() == "com.ubercab.driver") {
                        uberRoots.add(src)
                    } else {
                        try { src.recycle() } catch (_: Exception) {}
                    }
                }
            }
            uberRoots
        } else if (isNammaYatriEvent) {
            val nyRoots = mutableListOf<AccessibilityNodeInfo>()
            val active = try { rootInActiveWindow } catch (_: Exception) { null }
            if (active != null) {
                if (active.packageName?.toString() == NAMMA_YATRI_PKG) {
                    nyRoots.add(active)
                } else {
                    try { active.recycle() } catch (_: Exception) {}
                }
            }
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.LOLLIPOP) {
                windows?.forEach { w ->
                    val r = try { w.root } catch (_: Exception) { null } ?: return@forEach
                    if (r.packageName?.toString() == NAMMA_YATRI_PKG) {
                        val isDup = nyRoots.any { it == r }
                        if (!isDup) {
                            nyRoots.add(r)
                        } else {
                            try { r.recycle() } catch (_: Exception) {}
                        }
                    } else {
                        try { r.recycle() } catch (_: Exception) {}
                    }
                }
            }
            if (nyRoots.isEmpty()) {
                val src = try { event.source } catch (_: Exception) { null }
                if (src != null) {
                    if (src.packageName?.toString() == NAMMA_YATRI_PKG) {
                        nyRoots.add(src)
                    } else {
                        try { src.recycle() } catch (_: Exception) {}
                    }
                }
            }
            nyRoots
        } else if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.LOLLIPOP) {

            windows

                ?.filter { w -> w.root != null }

                ?.mapNotNull { w ->

                    try { w.root } catch (e: Exception) { null }

                }

                ?.ifEmpty { listOfNotNull(rootInActiveWindow) }

                ?: listOfNotNull(rootInActiveWindow)

        } else {

            listOfNotNull(rootInActiveWindow)

        }



        var rideCardFoundInAnyWindow = false



        for (root in allRoots) {

            try {

                val hadRideCard = processRideRequest(root, appConfig, targetLocations, now, prefs, cropRect)

                if (hadRideCard) rideCardFoundInAnyWindow = true

                // If cooldown was updated inside, a click happened — stop scanning other windows

                if ((cooldowns[pkg] ?: 0L) == now) break

            } catch (e: Exception) {

                Log.e(TAG, "Error processing window: ${e.message}")

            } finally {

                try { root.recycle() } catch (e: Exception) {}

            }

        }



        // Only show Scanning if NO window had a visible ride card
        if (!rideCardFoundInAnyWindow) {
            val isSmartFare = prefs.getBoolean("${appId}_smartFareMode", false)
            if (isSmartFare) {
                updateHUD("🟢 Smart Fare Active", "#882979FF", true)
            } else {
                updateHUD("🟢 Location Profile Active", "#8800C853", true)
            }
        }
        } catch (t: Throwable) {
            Log.e(TAG, "Safe catch onAccessibilityEvent: ${t.message}", t)
        }
    }



    // ─────────────────────────────────────────────────────────────────────────

    // Core: Process Ride Request

    // ─────────────────────────────────────────────────────────────────────────



    private fun extractDistances(root: AccessibilityNodeInfo, cropRect: android.graphics.Rect?): Pair<Float, Float> {

        val texts = mutableListOf<String>()

        collectTextList(root, texts, cropRect)

        

        val distances = mutableListOf<Float>()

        val regex = Regex("([0-9.]+)\\s*(km|m)\\b", RegexOption.IGNORE_CASE)

        

        for (text in texts) {

            val matches = regex.findAll(text)

            for (match in matches) {

                val valueStr = match.groupValues[1]

                val unit = match.groupValues[2].lowercase()

                try {

                    var value = valueStr.toFloat()

                    if (unit == "m") value /= 1000f // convert to km

                    distances.add(value)

                } catch (e: Exception) {}

            }

        }

        

        val pickup = if (distances.isNotEmpty()) distances[0] else -1f

        val drop = if (distances.size > 1) distances[1] else -1f

        return Pair(pickup, drop)

    }



    private fun collectLeafTexts(node: AccessibilityNodeInfo, result: MutableList<String>, cropRect: android.graphics.Rect?) {

        val initialSize = result.size

        for (i in 0 until node.childCount) {

            val child = node.getChild(i) ?: continue

            try { collectLeafTexts(child, result, cropRect) } finally { child.recycle() }

        }

        

        // If no text was found in children (or it has no children), check this node itself

        if (result.size == initialSize) {

            val t = node.text?.toString()?.trim() ?: node.contentDescription?.toString()?.trim()

            if (!t.isNullOrEmpty() && isNodeInCropRect(node, cropRect)) {

                result.add(t)

            }

        } else {

            // Also collect parent contentDescription if it contains fare or distance info (crucial for Uber)

            val desc = node.contentDescription?.toString()?.trim()

            if (!desc.isNullOrEmpty() && (desc.contains("₹") || desc.contains("rs", ignoreCase = true) || desc.matches(Regex(".*\\d+\\s*(km|m)\\b.*", RegexOption.IGNORE_CASE))) && isNodeInCropRect(node, cropRect)) {

                result.add(desc)

            }

        }

    }



    private fun extractPriceAndTip(root: AccessibilityNodeInfo, cropRect: android.graphics.Rect?): Pair<Float, Float> {

        val texts = mutableListOf<String>()

        collectLeafTexts(root, texts, cropRect)



        var maxFare = -1f

        var maxTip = -1f



        val currencyRegex = Regex("(?:₹|rs\\.?)\\s*([0-9]+\\.?[0-9]*)|([0-9]+\\.?[0-9]*)\\s*(?:₹|rs\\.?)", RegexOption.IGNORE_CASE)

        // Matches explicitly "+ 20 tip", "Tip: ₹20", "+ ₹20", "includes 20 tip", etc.

        val tipRegex = Regex("(?:\\+|tip|bonus|extra)[^0-9]*?([0-9]+\\.?[0-9]*)|([0-9]+\\.?[0-9]*)[^0-9]*?(?:tip|bonus|extra)", RegexOption.IGNORE_CASE)



        for (text in texts) {

            val tipMatch = tipRegex.find(text)

            if (tipMatch != null) {

                // We found a tip in this text node

                val tipValStr = tipMatch.groupValues[1].ifEmpty { tipMatch.groupValues[2] }

                try { 

                    val t = tipValStr.toFloat()

                    if (t > maxTip) maxTip = t 

                } catch (e: Exception) {}

                

                // Remove the tip portion and check if there's also a base fare in the same text

                val remainingText = text.replace(tipMatch.value, "")

                val fareMatches = currencyRegex.findAll(remainingText)

                for (m in fareMatches) {

                    val fStr = m.groupValues[1].ifEmpty { m.groupValues[2] }

                    try { 

                        val f = fStr.toFloat()

                        if (f > maxFare) maxFare = f 

                    } catch (e: Exception) {}

                }

            } else {

                // No tip, just look for regular fare

                val fareMatches = currencyRegex.findAll(text)

                for (m in fareMatches) {

                    val fStr = m.groupValues[1].ifEmpty { m.groupValues[2] }

                    try { 

                        val f = fStr.toFloat()

                        if (f > maxFare) maxFare = f 

                    } catch (e: Exception) {}

                }

            }

        }



        return Pair(maxFare, maxTip)

    }



    private fun processRideRequest(

        root: AccessibilityNodeInfo,

        appConfig: AppConfig,

        targetLocations: List<String>,

        now: Long,

        prefs: android.content.SharedPreferences,

        cropRect: android.graphics.Rect?

    ): Boolean {

        // Step 1: Find the Accept button / slider FIRST to determine the safe reading boundary

        val isUberApp = appConfig.packageName == "com.ubercab.driver"
        val isNammaYatriApp = appConfig.packageName == NAMMA_YATRI_PKG
        val rootPkg = root.packageName?.toString()
        if (isUberApp && rootPkg != "com.ubercab.driver") {
            return false
        }
        if (isNammaYatriApp && rootPkg != NAMMA_YATRI_PKG) {
            return false
        }

        if (isUberApp && shouldLogUber(now, lastUberDumpLogMs)) {
            val isSmart = prefs.getBoolean("uber_smartFareMode", false)
            Log.d(
                UBER_DEBUG_TAG,
                "ENTER processRideRequest: rootPkg=$rootPkg adb=${AdbManager.isConnected} smartFare=$isSmart targets=${targetLocations.size}"
            )
        }

        var porterSliderBounds: android.graphics.Rect? = null
        var forceGesture = false
        var acceptButton = if (appConfig.packageName == "com.theporter.android.driverapp") {
            val found = findPorterSliderNodeAndBounds(root, appConfig.acceptButtonKeywords, cropRect)
            porterSliderBounds = found?.second
            found?.first
        } else if (isUberApp) {
            val found = findUberAcceptNode(root, appConfig.acceptButtonKeywords)
            if (found != null) {
                forceGesture = found.second
                Log.d(TAG, "[UBER] Found visible Uber offer button (forceGesture=$forceGesture)")
            }
            found?.first
        } else if (isNammaYatriApp) {
            findNammaYatriAcceptButton(root, appConfig.acceptButtonKeywords)
        } else {
            findAcceptButton(root, appConfig.acceptButtonKeywords, cropRect)
        }

        if (isNammaYatriApp && shouldLogNammaYatri(now, lastNammaYatriDumpLogMs)) {
            lastNammaYatriDumpLogMs = now
            val btnRect = android.graphics.Rect()
            acceptButton?.getBoundsInScreen(btnRect)
            Log.d(
                NAMMA_YATRI_DEBUG_TAG,
                "ACCEPT_SCAN: result=${if (acceptButton != null) "FOUND" else "NULL"} rootPkg=$rootPkg visible=${acceptButton?.isVisibleToUser} clickable=${acceptButton?.isClickable} text='${acceptButton?.text}' desc='${acceptButton?.contentDescription}' bounds=$btnRect"
            )
            dumpNammaYatriNodesLimited(root, maxNodes = 40)
        }

        // If there's no Accept button on screen or it is not visible/dismissing → check Uber OCR-First fallback
        if (acceptButton == null || !acceptButton.isVisibleToUser) {
            if (isUberApp) {
                if (isUberIdleScreen(root)) {
                    if (shouldLogUber(now, lastUberDumpLogMs)) {
                        lastUberDumpLogMs = now
                        Log.d(UBER_DEBUG_TAG, "IN_APP_IDLE: skipping OCR (idle screen markers visible)")
                    }
                    return false
                }
                if (now - lastUberOcrScanMs >= UBER_OCR_THROTTLE_MS && !isUberOcrRunning.get()) {
                    lastUberOcrScanMs = now
                    Log.d(UBER_DEBUG_TAG, "IN_APP_OCR_TRIGGER: rootPkg=$rootPkg (non-idle minimal tree)")
                    runUberOcrFallback(null, targetLocations, prefs, now, "IN_APP")
                    return true
                }
            }
            return false
        }

        if (isUberApp) {
            val btnRect = android.graphics.Rect()
            acceptButton.getBoundsInScreen(btnRect)
            Log.d(
                UBER_DEBUG_TAG,
                "BUTTON_FOUND: text='${acceptButton.text}' desc='${acceptButton.contentDescription}' cls='${acceptButton.className?.toString()?.substringAfterLast('.')}' visible=${acceptButton.isVisibleToUser} clickable=${acceptButton.isClickable} forceGesture=$forceGesture bounds=$btnRect"
            )
        }





        // Step 2: Build a dynamic crop rect — only read text ABOVE the Accept button

        // This prevents "View Rate Card", ads, earnings, etc. from being read as locations

        val acceptBounds = android.graphics.Rect()

        if (porterSliderBounds != null) {
            acceptBounds.set(porterSliderBounds)
        } else {
            acceptButton.getBoundsInScreen(acceptBounds)
        }

        val dynamicCropRect = if (appConfig.packageName == "com.ubercab.driver" || appConfig.packageName == "com.zomato.delivery") {
            null // Uber uses OCR dynamic card crop; Zomato swipes accept button directly
        } else if (acceptBounds.top > 0) {
            android.graphics.Rect(0, 0, 9999, acceptBounds.top)
        } else {
            null
        }

        Log.d(TAG, "[${appConfig.displayName}] Accept button top: ${acceptBounds.top} → reading text above Y=${acceptBounds.top}")



        // Step 3: Extract data using the dynamic crop rect (only ride card area)

        val pickupText: String
        val dropText: String
        val pickupKm: Float
        val dropKm: Float
        val baseFare: Float
        val tipAmt: Float

        if (appConfig.packageName == "com.theporter.android.driverapp") {
            val porterData = extractPorterRideData(root, dynamicCropRect)
            pickupText = porterData.pickupText
            dropText = porterData.dropText
            pickupKm = porterData.pickupKm
            dropKm = porterData.dropKm
            baseFare = porterData.fare
            tipAmt = -1f
        } else if (appConfig.packageName == NAMMA_YATRI_PKG) {
            Log.d(NAMMA_YATRI_DEBUG_TAG, "ENTER: acceptTop=${acceptBounds.top}, cropTop=${dynamicCropRect?.top}")
            val nyData = extractNammaYatriRideData(root, dynamicCropRect)
            pickupText = nyData.pickupText
            dropText = nyData.dropText
            pickupKm = nyData.pickupKm
            dropKm = nyData.dropKm
            baseFare = nyData.fare
            tipAmt = -1f
        } else {
            val locs = extractLocations(root, appConfig, dynamicCropRect)
            pickupText = locs.first
            dropText = locs.second
            if (appConfig.packageName == "com.rapido.rider") {
                Log.d(
                    RAPIDO_DEBUG_TAG,
                    "FINAL_EXTRACTED: pickup='$pickupText' drop='$dropText' (cropTop=${dynamicCropRect?.top})"
                )
            }
            val dists = extractDistances(root, dynamicCropRect)
            pickupKm = dists.first
            dropKm = dists.second
            val priceTip = extractPriceAndTip(root, dynamicCropRect)
            baseFare = priceTip.first
            tipAmt = priceTip.second
        }



        // ── DEBUG LOGS — remove after testing ──

        Log.d(TAG, "[${appConfig.displayName}] pickup='$pickupText'")

        Log.d(TAG, "[${appConfig.displayName}] drop='$dropText'")

        Log.d(TAG, "[${appConfig.displayName}] pickupKm=$pickupKm dropKm=$dropKm fare=$baseFare")

        Log.d(TAG, "[${appConfig.displayName}] targetLocations=$targetLocations")



        // Broadcast DETECTED event to UI for live incoming ride display
        val detectKey = "${appConfig.displayName}|$dropText|$baseFare"
        val lastDetect = lastDetectTimes[detectKey] ?: 0L
        if (now - lastDetect > 3000L) {
            lastDetectTimes[detectKey] = now
            val detectedMap = mapOf<String, Any>(
                "timestamp" to now,
                "appName" to appConfig.displayName,
                "location" to (if (dropText.isNotEmpty()) dropText else "Incoming Ride"),
                "status" to "DETECTED",
                "pickupKm" to pickupKm.toDouble(),
                "dropKm" to dropKm.toDouble(),
                "fare" to baseFare.toDouble(),
                "tip" to tipAmt.toDouble(),
                "pickupLocation" to pickupText,
                "dropLocation" to dropText
            )
            onRideEvent?.invoke(detectedMap)
            onRideDetected?.invoke(appConfig.displayName, "Incoming: $dropText")
        }

        // Step 4: Match check (Location vs Smart Fare)
        val appId = appConfig.prefKeyEnabled.removePrefix("enabled_")
        val isSmartFareMode = prefs.getBoolean("${appId}_smartFareMode", false)

        // ── ALWAYS ROUTE UBER TO OCR FALLBACK ──
        // In Uber, accessibility nodes NEVER expose pickupKm, dropKm, or fare (they return -1.0).
        // Routing directly to OCR ensures real pickup and drop distances are accurately validated
        // against user thresholds, preventing unwanted far-away pickups from being accepted.
        if (appConfig.packageName == "com.ubercab.driver") {
            Log.d(TAG, "[UBER] Accept button detected. Always routing to OCR fallback for real distance & fare validation...")
            runUberOcrFallback(acceptBounds, targetLocations, prefs, now)
            return true
        }

        var effectiveDropText = dropText

        val isLocationMatch: Boolean
        val matchedLocation: String?
        var blockedDrop: String? = null
        if (appConfig.packageName == "com.zomato.delivery") {
            // Zomato food delivery: No location check required
            isLocationMatch = true
            matchedLocation = "Zomato Order"
        } else if (isSmartFareMode) {
            // STRICT VALIDATION FOR SMART FARE MODE:
            // 1. Must have a real fare > 0 (prevents false click when card is dismissing / text is gone)
            if (baseFare <= 0f) {
                Log.d(TAG, "[${appConfig.displayName}] Smart Fare active but baseFare <= 0 (not a valid ride card). Ignoring.")
                return false
            }
            // 2. Must have at least dropKm, pickupKm, or drop location text
            if (dropKm <= 0f && pickupKm <= 0f && effectiveDropText.isEmpty()) {
                Log.d(TAG, "[${appConfig.displayName}] Smart Fare active but no distance or drop info found. Likely closing card. Ignoring.")
                return false
            }
            blockedDrop = findBlockedDropMatch(effectiveDropText, null, prefs)
            if (blockedDrop != null) {
                isLocationMatch = false
                matchedLocation = null
                Log.d(TAG, "[${appConfig.displayName}] Smart Fare blocked drop matched: '$blockedDrop' in '$effectiveDropText'")
            } else {
                isLocationMatch = true
                matchedLocation = "Smart Fare"
            }
        } else {
            if (effectiveDropText.isEmpty()) {
                // Drop text was not found! DO NOT fallback to allText. Do NOT click accept!
                Log.d(TAG, "[${appConfig.displayName}] Drop text not found in Location Profile mode. Skipping accept.")
                updateHUD("⚠️ Drop Text Not Found", "#88FF9800", true, lockDurationMs = 3000L)
                return true
            }
            matchedLocation = targetLocations.firstOrNull { loc ->
                effectiveDropText.contains(loc, ignoreCase = true)
            }
            isLocationMatch = (matchedLocation != null)
        }
        Log.d(TAG, "[${appConfig.displayName}] isSmartFareMode=$isSmartFareMode isLocationMatch=$isLocationMatch matched='$matchedLocation'")

        // Step 5: Distance & Price Validation (reads Global Filters, falls back to per-app settings)
        val pickupMin = prefs.getFloat("global_pickup_min", prefs.getFloat("pickup_min_$appId", 0.0f))
        val pickupMax = prefs.getFloat("global_pickup_max", prefs.getFloat("pickup_max_$appId", 5.0f))
        val dropMin = prefs.getFloat("global_drop_min", prefs.getFloat("drop_min_$appId", 0.0f))
        val dropMax = prefs.getFloat("global_drop_max", prefs.getFloat("drop_max_$appId", 50.0f))
        val priceMin = prefs.getFloat("global_price_min", prefs.getFloat("price_min_$appId", 0.0f))
        val priceMax = prefs.getFloat("global_price_max", prefs.getFloat("price_max_$appId", 1500.0f))

        val isPickupInRange = pickupKm == -1f || (pickupKm in pickupMin..pickupMax)
        val isDropInRange = dropKm == -1f || (dropKm in dropMin..dropMax)
        val isPriceInRange = if (isSmartFareMode) {
            baseFare > 0f && (baseFare in priceMin..priceMax)
        } else {
            baseFare == -1f || (baseFare in priceMin..priceMax)
        }

        val isMatch = if (appConfig.packageName == "com.zomato.delivery") {
            true // Zomato accepts immediately when "Swipe to accept" is present
        } else {
            isLocationMatch && isPickupInRange && isDropInRange && isPriceInRange
        }

        Log.d(TAG, "[${appConfig.displayName}] Global Filters -> Ride(P: ${pickupKm}km, D: ${dropKm}km, Fare: ₹$baseFare) vs Limits(P: $pickupMin..$pickupMax, D: $dropMin..$dropMax, Price: ₹$priceMin..₹$priceMax) => pickupInRange=$isPickupInRange, dropInRange=$isDropInRange, priceInRange=$isPriceInRange, isMatch=$isMatch")
        if (appConfig.packageName == NAMMA_YATRI_PKG) {
            Log.d(
                NAMMA_YATRI_DEBUG_TAG,
                "DECISION: isMatch=$isMatch smartFare=$isSmartFareMode blockedDrop=$blockedDrop pickupInRange=$isPickupInRange dropInRange=$isDropInRange priceInRange=$isPriceInRange"
            )
        }

        val pStr = if (pickupKm >= 0) pickupKm else "?"
        val dStr = if (dropKm >= 0) dropKm else "?"
        val prStr = if (baseFare >= 0) "₹$baseFare" else "?"
        val tpStr = if (tipAmt >= 0) ", Tip: ₹$tipAmt" else ""
        val distStr = " (P: ${pStr}km, D: ${dStr}km, $prStr$tpStr)"

        // Ensure we get the bounds for blocker / swipe
        val bounds = android.graphics.Rect()
        if (porterSliderBounds != null) {
            bounds.set(porterSliderBounds)
        } else {
            acceptButton.getBoundsInScreen(bounds)
        }

        if (appConfig.packageName == "com.olacabs.oladriver") {
            prefs.edit()
                .putInt("ola_accept_left", bounds.left)
                .putInt("ola_accept_top", bounds.top)
                .putInt("ola_accept_right", bounds.right)
                .putInt("ola_accept_bottom", bounds.bottom)
                .apply()
        }

        if (!isMatch) {
            if (blockedDrop != null) {
                val reasonText = "Blocked Drop: $blockedDrop"
                updateHUD("🚫 Blocked Drop: $blockedDrop", "#88D32F2F", true, lockDurationMs = 3500L)
                val didDecline = performAutoDecline(appConfig.packageName, root, acceptButton, bounds, prefs)
                val skipLoc = if (effectiveDropText.isNotEmpty()) effectiveDropText else "Smart Fare"
                saveRideHistory(appConfig.displayName, skipLoc + distStr, "SKIPPED", pickupKm, dropKm, baseFare, tipAmt, pickupText, effectiveDropText, reasonText, didDecline)
                return true
            }

            val reasons = mutableListOf<String>()
            if (!isPriceInRange) {
                if (baseFare > 0f) {
                    reasons.add("Fare ₹${baseFare.toInt()} (Range: ₹${priceMin.toInt()}-₹${priceMax.toInt()})")
                } else {
                    reasons.add("Fare Out of Range")
                }
            }
            if (!isPickupInRange) {
                reasons.add("Pickup ${pStr}km (Max ${pickupMax}km)")
            }
            if (!isDropInRange) {
                reasons.add("Drop ${dStr}km (${dropMin}-${dropMax}km)")
            }
            if (!isLocationMatch && !isSmartFareMode) {
                reasons.add("Location Not Matched")
            }
            val skipReason = if (reasons.isNotEmpty()) reasons.joinToString(" • ") else "Filter Mismatch"

            if (isSmartFareMode) {
                updateHUD("❌ Fare Out of Range", "#88D32F2F", true, lockDurationMs = 3500L)
                val didDecline = performAutoDecline(appConfig.packageName, root, acceptButton, bounds, prefs)
                val skipLoc = if (effectiveDropText.isNotEmpty()) effectiveDropText else "Smart Fare"
                saveRideHistory(appConfig.displayName, skipLoc + distStr, "SKIPPED", pickupKm, dropKm, baseFare, tipAmt, pickupText, effectiveDropText, skipReason, didDecline)
            } else if (effectiveDropText.isNotEmpty()) {
                updateHUD("❌ Skip: $effectiveDropText", "#88D32F2F", true, lockDurationMs = 3500L)
                val didDecline = performAutoDecline(appConfig.packageName, root, acceptButton, bounds, prefs)
                saveRideHistory(appConfig.displayName, effectiveDropText + distStr, "SKIPPED", pickupKm, dropKm, baseFare, tipAmt, pickupText, effectiveDropText, skipReason, didDecline)
            } else {
                updateHUD("⚠️ Drop Text Not Found", "#88FF9800", true, lockDurationMs = 3000L)
            }
            return true
        }

        if (appConfig.packageName == "com.zomato.delivery") {
            Log.d(TAG, "[ZOMATO] Zomato Order Found! Swipe to accept triggered.")
            updateHUD("🎯 Zomato Order!", "#88E23744", true, lockDurationMs = 2500L)
        } else if (appConfig.packageName != "com.rapido.rider" && appConfig.packageName != "com.theporter.android.driverapp") {
            if (isSmartFareMode) {
                Log.d(TAG, "[${appConfig.displayName}] Smart Fare Match Found! Drop: '$effectiveDropText'")
                updateHUD("🎯 Fare OK!", "#882979FF", true, lockDurationMs = 2500L)
            } else {
                Log.d(TAG, "[${appConfig.displayName}] Target Match Found! Drop: '$effectiveDropText'")
                updateHUD("🎯 Found: $matchedLocation", "#88FF9800", true, lockDurationMs = 2500L)
            }
        }



        if (appConfig.packageName == "com.olacabs.oladriver") {

            
            val btnText = acceptButton.text?.toString()?.lowercase() ?: acceptButton.contentDescription?.toString()?.lowercase() ?: ""

            if (btnText.contains("accept in")) {

                Log.d(TAG, "[OLA] Waiting for countdown... Button text: $btnText")

                updateHUD("⏳ Waiting...", "#FF9800", true)

                return true

            }

        }



        // Step 6: ✅ MATCH — Click / Swipe!

        if (appConfig.packageName != "com.rapido.rider" && appConfig.packageName != "com.theporter.android.driverapp") {
            Log.d(TAG, "[${appConfig.displayName}] ✅ MATCH! Clicking...")
            updateHUD("✅ ACCEPTED!", "#FF00C853", true, lockDurationMs = 4000L)
            showClickEffect(bounds)
        }



        val clicked = if (forceGesture) {

            performGestureClick(bounds)

            true

        } else {

            if (appConfig.packageName == "com.olacabs.oladriver") {

                if (!AdbManager.isConnected) {
                    Log.w(TAG, "[OLA] Wi-Fi ADB disconnected. Blocking simulated click for OLA safety.")
                    updateHUD("⚠️ Connect Wi-Fi ADB for OLA", "#88FF9800", true, lockDurationMs = 3000L)
                    return true
                }

                Log.d(TAG, "[OLA] Auto-accepting OLA ride...")

                Log.d(TAG, "[OLA] Executing ADB hardware tap & swipe...")
                AdbManager.tap(bounds.exactCenterX(), bounds.exactCenterY())
                AdbManager.swipe(bounds.left.toFloat(), bounds.exactCenterY(), bounds.right.toFloat(), bounds.exactCenterY())

                acceptButton.performAction(AccessibilityNodeInfo.ACTION_CLICK)

                performGestureClick(bounds)

                performGestureSwipe(bounds)

                true

            } else if (appConfig.packageName == "com.ubercab.driver") {

                if (!AdbManager.isConnected) {
                    Log.w(TAG, "[UBER] Wi-Fi ADB disconnected. Blocking simulated click for Uber safety.")
                    updateHUD("⚠️ Connect Wi-Fi ADB for Uber", "#88FF9800", true, lockDurationMs = 3000L)
                    return true
                }

                Log.d(TAG, "[UBER] Auto-accepting Uber ride via Match button...")

                Log.d(TAG, "[UBER] Executing ADB hardware tap at (${bounds.exactCenterX()}, ${bounds.exactCenterY()})...")
                AdbManager.tap(bounds.exactCenterX(), bounds.exactCenterY())

                acceptButton.performAction(AccessibilityNodeInfo.ACTION_CLICK)

                performGestureClick(bounds)

                true

            } else if (appConfig.packageName == "com.rapido.rider") {

                val delayMs = prefs.getLong("rapido_click_delay", 50L).coerceAtLeast(0L)
                val clickX = bounds.exactCenterX()
                val clickY = bounds.exactCenterY()
                val acceptBoundsCopy = android.graphics.Rect(bounds)

                // Mark cooldown immediately so duplicate events don't trigger another burst
                cooldowns[appConfig.packageName] = now

                val postClickFeedback = Runnable {
                    showClickEffect(acceptBoundsCopy)
                    vibrateDevice()
                    val total = prefs.getInt(KEY_TOTAL_ACCEPTED, 0) + 1
                    prefs.edit().putInt(KEY_TOTAL_ACCEPTED, total).apply()
                    val computedLocation = (if (dropText.isNotEmpty()) dropText else (matchedLocation ?: if (isSmartFareMode) "Smart Fare Match" else "")) + distStr
                    saveRideHistory(appConfig.displayName, computedLocation, "ACCEPTED", pickupKm, dropKm, baseFare, tipAmt, pickupText, dropText)
                    val earnedFare = (if (baseFare > 0f) baseFare.toDouble() else 0.0) + (if (tipAmt > 0f) tipAmt.toDouble() else 0.0)
                    onRideAccepted?.invoke(appConfig.displayName, computedLocation, earnedFare)
                    updateNotification("✅ [${appConfig.displayName}] Trip #$total Accepted → $computedLocation")
                    updateHUD("✅ ACCEPTED!", "#FF00C853", true, lockDurationMs = 4000L)
                    Log.d(TAG, "🎉 [RAPIDO] 3x Accepted (${delayMs}ms mode)! Total: $total")
                }

                if (delayMs <= 0L) {
                    // 0ms Turbo Mode: Fire 3x rapid click IMMEDIATELY inline (zero Handler queue wait)
                    Log.d(TAG, "[RAPIDO] 0ms INSTANT 3x click firing at (${clickX}, ${clickY})")
                    performRapidoTripleClick(clickX, clickY, acceptButton, appConfig.acceptButtonKeywords)
                    rapidoClickHandler.post(postClickFeedback)
                } else {
                    Log.d(TAG, "[RAPIDO] Scheduling 3x click at (${clickX}, ${clickY}) after ${delayMs}ms")
                    rapidoClickHandler.postDelayed({
                        performRapidoTripleClick(clickX, clickY, null, appConfig.acceptButtonKeywords)
                        postClickFeedback.run()
                    }, delayMs)
                }

                return true

            } else if (appConfig.packageName == "com.theporter.android.driverapp") {
                Log.d(TAG, "[PORTER] Match found! Immediately swiping Left-to-Right on slider bounds: $bounds")
                cooldowns[appConfig.packageName] = now
                val swiped = performPorterSwipe(bounds)
                if (!swiped && AdbManager.isConnected) {
                    val startX = bounds.left.toFloat() + (bounds.width() * 0.08f)
                    val endX = bounds.right.toFloat() - (bounds.width() * 0.06f)
                    val centerY = bounds.exactCenterY()
                    AdbManager.swipeAsync(startX, centerY, endX, centerY, 200)
                }
                updateHUD("✅ ACCEPTED!", "#FF00C853", true, lockDurationMs = 4000L)
                showClickEffect(bounds)
                true
            } else if (appConfig.packageName == "com.zomato.delivery") {
                Log.d(TAG, "[ZOMATO] Auto-swiping Zomato order via 'Swipe to accept' slider at bounds: $bounds")
                if (AdbManager.isConnected) {
                    val startX = bounds.left.toFloat() + (bounds.width() * 0.1f)
                    val centerY = bounds.exactCenterY()
                    val endX = bounds.right.toFloat() - (bounds.width() * 0.1f)
                    AdbManager.swipe(startX, centerY, endX, centerY)
                }
                performGestureSwipe(bounds)
                true
            } else if (appConfig.packageName == NAMMA_YATRI_PKG) {
                var actionClicked = false
                if (acceptButton.isClickable) {
                    actionClicked = acceptButton.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                } else {
                    var parent = acceptButton.parent
                    while (parent != null && !actionClicked) {
                        if (parent.isClickable) {
                            actionClicked = parent.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                            break
                        }
                        parent = parent.parent
                    }
                }
                if (!actionClicked) {
                    Log.d(NAMMA_YATRI_DEBUG_TAG, "ACTION_CLICK returned false, falling back to gesture click at $bounds")
                    performGestureClick(bounds)
                }
                true
            } else {
                acceptButton.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            }

        }



        if (clicked) {

            cooldowns[appConfig.packageName] = now

            val total = prefs.getInt(KEY_TOTAL_ACCEPTED, 0) + 1

            prefs.edit().putInt(KEY_TOTAL_ACCEPTED, total).apply()

            vibrateDevice()

            val finalLocation = (if (effectiveDropText.isNotEmpty()) effectiveDropText else (matchedLocation ?: if (isSmartFareMode) "Smart Fare Match" else "")) + distStr

            saveRideHistory(appConfig.displayName, finalLocation, "ACCEPTED", pickupKm, dropKm, baseFare, tipAmt, pickupText, effectiveDropText)

            val earnedFare = (if (baseFare > 0f) baseFare.toDouble() else 0.0) + (if (tipAmt > 0f) tipAmt.toDouble() else 0.0)

            onRideAccepted?.invoke(appConfig.displayName, finalLocation, earnedFare)

            updateNotification("✅ [${appConfig.displayName}] Trip #$total Accepted → $finalLocation")

            Log.d(TAG, "🎉 [${appConfig.displayName}] Accepted! Total: $total")

        }

        

        return true

    }

    // ─────────────────────────────────────────────────────────────────────────
    // Uber On-Device Screen Text Recognition (ML Kit OCR Fallback)
    // ─────────────────────────────────────────────────────────────────────────

    private fun runUberOcrFallback(
        acceptBounds: android.graphics.Rect?,
        targetLocations: List<String>,
        prefs: android.content.SharedPreferences,
        timestamp: Long,
        sourceTag: String = "IN_APP"
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            Log.d(TAG, "[UBER OCR] Android version < 30 (R), takeScreenshot not supported via AccessibilityService.")
            Log.d(UBER_DEBUG_TAG, "OCR_SKIP ($sourceTag): SDK ${Build.VERSION.SDK_INT} < 30")
            updateHUD("⚠️ Uber OCR requires Android 11+", "#88FF9800", true, lockDurationMs = 3000L)
            return
        }

        if (!isUberOcrRunning.compareAndSet(false, true)) {
            Log.d(TAG, "[UBER OCR] OCR is already in progress, skipping duplicate call.")
            Log.d(UBER_DEBUG_TAG, "OCR_SKIP ($sourceTag): isUberOcrRunning=true")
            return
        }

        val lastClick = cooldowns["com.ubercab.driver"] ?: 0L
        if (System.currentTimeMillis() - lastClick < COOLDOWN_MS) {
            Log.d(TAG, "[UBER OCR] In cooldown, ignoring OCR.")
            Log.d(UBER_DEBUG_TAG, "OCR_SKIP ($sourceTag): in cooldown")
            isUberOcrRunning.set(false)
            return
        }

        Log.d(TAG, "[UBER OCR] Taking silent screenshot for Uber text recognition...")
        Log.d(UBER_DEBUG_TAG, "OCR_START ($sourceTag): acceptBounds=$acceptBounds")

        takeScreenshot(Display.DEFAULT_DISPLAY, ocrExecutor, object : TakeScreenshotCallback {
            override fun onSuccess(screenshotResult: ScreenshotResult) {
                try {
                    val hardwareBuffer = screenshotResult.hardwareBuffer
                    if (hardwareBuffer == null) {
                        Log.e(TAG, "[UBER OCR] hardwareBuffer is null!")
                        isUberOcrRunning.set(false)
                        return
                    }

                    val colorSpace = screenshotResult.colorSpace ?: ColorSpace.get(ColorSpace.Named.SRGB)
                    val bitmap = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        Bitmap.wrapHardwareBuffer(hardwareBuffer, colorSpace)
                    } else null

                    hardwareBuffer.close()

                    if (bitmap == null) {
                        Log.e(TAG, "[UBER OCR] Failed to wrap HardwareBuffer.")
                        isUberOcrRunning.set(false)
                        return
                    }

                    val softBitmap = try {
                        val sb = Bitmap.createBitmap(bitmap.width, bitmap.height, Bitmap.Config.ARGB_8888)
                        val canvas = android.graphics.Canvas(sb)
                        canvas.drawBitmap(bitmap, 0f, 0f, null)
                        sb
                    } catch (e: Throwable) {
                        bitmap.copy(Bitmap.Config.ARGB_8888, false)
                    } finally {
                        bitmap.recycle()
                    }

                    if (softBitmap == null) {
                        Log.e(TAG, "[UBER OCR] Failed to convert HardwareBuffer to software Bitmap.")
                        isUberOcrRunning.set(false)
                        return
                    }

                    var cropLeft = 0
                    var cropTop = 0
                    val fullScreenWidth = softBitmap.width
                    val fullScreenHeight = softBitmap.height

                    // Dynamically crop full-width to the Uber Ride Card area (bottom 70% for OCR-First mode)
                    val croppedCardBitmap = try {
                        if (acceptBounds != null && acceptBounds.width() > 40 && acceptBounds.height() > 20 && acceptBounds.top > 100) {
                            cropLeft = 0
                            val cardRight = softBitmap.width
                            val cardBottom = (acceptBounds.bottom + 30).coerceIn(1, softBitmap.height)
                            val minCardHeight = (softBitmap.height * 0.45f).toInt()
                            val estimatedCardHeight = maxOf(minCardHeight, (acceptBounds.width() * 1.35f).toInt())
                            cropTop = (cardBottom - estimatedCardHeight).coerceIn(
                                (softBitmap.height * 0.25f).toInt(),
                                (acceptBounds.top - 100).coerceAtLeast(0)
                            )
                            val cardWidth = cardRight - cropLeft
                            val cardHeight = (cardBottom - cropTop).coerceAtLeast(1)
                            Log.d(TAG, "[UBER OCR] Cropping to Ride Card: ($cropLeft, $cropTop, $cardRight, $cardBottom) [${cardWidth}x${cardHeight}]")
                            Log.d(UBER_DEBUG_TAG, "OCR_CROP ($sourceTag): screen=${softBitmap.width}x${softBitmap.height} crop=($cropLeft,$cropTop,$cardRight,$cardBottom) [${cardWidth}x${cardHeight}]")
                            Bitmap.createBitmap(softBitmap, cropLeft, cropTop, cardWidth, cardHeight)
                        } else {
                            cropLeft = 0
                            cropTop = (softBitmap.height * 0.30f).toInt()
                            val cardHeight = (softBitmap.height - cropTop).coerceAtLeast(1)
                            Log.d(TAG, "[UBER OCR] OCR-First crop to bottom 70%: (0, $cropTop, ${softBitmap.width}, ${softBitmap.height})")
                            Log.d(UBER_DEBUG_TAG, "OCR_CROP ($sourceTag): screen=${softBitmap.width}x${softBitmap.height} crop=(0,$cropTop,${softBitmap.width},${softBitmap.height})")
                            Bitmap.createBitmap(softBitmap, cropLeft, cropTop, softBitmap.width, cardHeight)
                        }
                    } catch (e: Throwable) {
                        cropLeft = 0
                        cropTop = 0
                        Log.w(TAG, "[UBER OCR] Card crop failed (${e.message}), using full screen bitmap.")
                        softBitmap
                    }

                    val image = InputImage.fromBitmap(croppedCardBitmap, 0)
                    textRecognizer.process(image)
                        .addOnSuccessListener(ocrExecutor) { visionText ->
                            try {
                                if (croppedCardBitmap != softBitmap) {
                                    croppedCardBitmap.recycle()
                                }
                                softBitmap.recycle()
                            } catch (e: Exception) {}
                            isUberOcrRunning.set(false)
                            parseAndExecuteUberOcr(
                                visionText,
                                acceptBounds,
                                cropLeft,
                                cropTop,
                                fullScreenWidth,
                                fullScreenHeight,
                                sourceTag,
                                targetLocations,
                                prefs,
                                timestamp
                            )
                        }
                        .addOnFailureListener(ocrExecutor) { e ->
                            try {
                                if (croppedCardBitmap != softBitmap) {
                                    croppedCardBitmap.recycle()
                                }
                                softBitmap.recycle()
                            } catch (e: Exception) {}
                            isUberOcrRunning.set(false)
                            Log.e(TAG, "[UBER OCR] Text recognition failed: ${e.message}", e)
                            val trace = e.stackTraceToString().lines().take(5).joinToString(" | ")
                            Log.d(UBER_DEBUG_TAG, "OCR_FAIL: mlkit=${e.message} trace=$trace")
                        }
                } catch (e: Throwable) {
                    isUberOcrRunning.set(false)
                    Log.e(TAG, "[UBER OCR] Error processing screenshot: ${e.message}", e)
                    val trace = e.stackTraceToString().lines().take(5).joinToString(" | ")
                    Log.d(UBER_DEBUG_TAG, "OCR_FAIL: screenshotProcess=${e.message} trace=$trace")
                }
            }

            override fun onFailure(errorCode: Int) {
                isUberOcrRunning.set(false)
                Log.e(TAG, "[UBER OCR] takeScreenshot failed with error code: $errorCode")
                Log.d(UBER_DEBUG_TAG, "OCR_FAIL: takeScreenshot errorCode=$errorCode")
            }
        })
    }

    private fun findUberButtonInOcr(
        visionText: com.google.mlkit.vision.text.Text,
        cropLeft: Int,
        cropTop: Int,
        screenHeightPx: Int
    ): Pair<android.graphics.Rect, String>? {
        val uberKeywords = APP_CONFIGS.find { it.packageName == "com.ubercab.driver" }
            ?.acceptButtonKeywords ?: listOf("match", "confirm", "accept", "tap to accept")
        val minCenterY = (screenHeightPx * 0.45f).toInt()
        val candidates = mutableListOf<Pair<android.graphics.Rect, String>>()

        for (block in visionText.textBlocks) {
            for (line in block.lines) {
                val lineBox = line.boundingBox
                val lineText = line.text.trim()
                if (lineBox != null && isUberOfferButtonText(lineText, uberKeywords)) {
                    val mapped = android.graphics.Rect(
                        cropLeft + lineBox.left,
                        cropTop + lineBox.top,
                        cropLeft + lineBox.right,
                        cropTop + lineBox.bottom
                    )
                    if (mapped.centerY() >= minCenterY && mapped.width() > 20 && mapped.height() > 10) {
                        candidates.add(Pair(mapped, lineText))
                        continue
                    }
                }
                for (elem in line.elements) {
                    val elemBox = elem.boundingBox ?: continue
                    val elemText = elem.text.trim()
                    if (isUberOfferButtonText(elemText, uberKeywords)) {
                        val mapped = android.graphics.Rect(
                            cropLeft + elemBox.left,
                            cropTop + elemBox.top,
                            cropLeft + elemBox.right,
                            cropTop + elemBox.bottom
                        )
                        if (mapped.centerY() >= minCenterY && mapped.width() > 20 && mapped.height() > 10) {
                            candidates.add(Pair(mapped, elemText))
                        }
                    }
                }
            }
        }

        return candidates.maxByOrNull { it.first.bottom }
    }

    private fun findUberDeclineButtonInOcr(
        visionText: com.google.mlkit.vision.text.Text,
        cropLeft: Int,
        cropTop: Int,
        screenWidthPx: Int,
        acceptBounds: android.graphics.Rect
    ): android.graphics.Rect? {
        val minCenterX = (screenWidthPx * 0.50f).toInt()
        val paddedAccept = android.graphics.Rect(acceptBounds).apply { inset(-10, -10) }
        val candidates = mutableListOf<android.graphics.Rect>()

        for (block in visionText.textBlocks) {
            for (line in block.lines) {
                val lineText = line.text.trim()
                val lineBox = line.boundingBox
                if (lineBox != null && (lineText.equals("x", ignoreCase = true) || lineText == "×")) {
                    val mapped = android.graphics.Rect(
                        cropLeft + lineBox.left,
                        cropTop + lineBox.top,
                        cropLeft + lineBox.right,
                        cropTop + lineBox.bottom
                    )
                    if (mapped.centerX() > minCenterX &&
                        mapped.bottom <= acceptBounds.top - 40 &&
                        mapped.width() in 8..160 &&
                        mapped.height() in 8..160 &&
                        !android.graphics.Rect.intersects(paddedAccept, mapped)
                    ) {
                        candidates.add(mapped)
                        continue
                    }
                }
                for (elem in line.elements) {
                    val elemText = elem.text.trim()
                    val elemBox = elem.boundingBox ?: continue
                    if (elemText.equals("x", ignoreCase = true) || elemText == "×") {
                        val mapped = android.graphics.Rect(
                            cropLeft + elemBox.left,
                            cropTop + elemBox.top,
                            cropLeft + elemBox.right,
                            cropTop + elemBox.bottom
                        )
                        if (mapped.centerX() > minCenterX &&
                            mapped.bottom <= acceptBounds.top - 40 &&
                            mapped.width() in 8..160 &&
                            mapped.height() in 8..160 &&
                            !android.graphics.Rect.intersects(paddedAccept, mapped)
                        ) {
                            candidates.add(mapped)
                        }
                    }
                }
            }
        }

        return candidates.minByOrNull { it.top }
    }

    private fun parseAndExecuteUberOcr(
        visionText: com.google.mlkit.vision.text.Text,
        acceptBounds: android.graphics.Rect?,
        cropLeft: Int,
        cropTop: Int,
        screenWidthPx: Int,
        screenHeightPx: Int,
        sourceTag: String,
        targetLocations: List<String>,
        prefs: android.content.SharedPreferences,
        timestamp: Long
    ) {
        val sortedLines = visionText.textBlocks
            .flatMap { it.lines }
            .sortedBy { it.boundingBox?.top ?: 0 }
            .map { it.text.trim() }
            .filter { it.isNotEmpty() }

        val rawText = sortedLines.joinToString("\n")
        Log.d(TAG, "[UBER OCR] Cropped Card Sorted OCR Lines (${sortedLines.size}):\n$rawText")
        Log.d(UBER_DEBUG_TAG, "OCR_LINES ($sourceTag, ${sortedLines.size}): ${sortedLines.joinToString(" | ")}")

        val effectiveAcceptBounds = if (acceptBounds != null) {
            acceptBounds
        } else {
            val ocrMatch = findUberButtonInOcr(visionText, cropLeft, cropTop, screenHeightPx)
            if (ocrMatch == null) {
                Log.d(UBER_DEBUG_TAG, "OCR_NO_BUTTON ($sourceTag): no valid offer button in ${sortedLines.size} lines")
                return
            }
            Log.d(
                UBER_DEBUG_TAG,
                "OCR_BUTTON_FOUND ($sourceTag): text='${ocrMatch.second}' mappedBounds=${ocrMatch.first} tap=(${ocrMatch.first.exactCenterX().toInt()}, ${ocrMatch.first.exactCenterY().toInt()})"
            )
            ocrMatch.first
        }

        fun isNoiseLine(t: String): Boolean {
            val lower = t.lowercase()
            if (lower.length <= 1) return true
            if (lower.matches(Regex("""^\d+$"""))) return true
            val blacklist = listOf(
                "accessibility", "profile active", "dist out of", "fare out of", "auto clicker",
                "cash payment", "payment", "smart fare", "match", "confirm", "tap to accept",
                "airport", "alrport", "hospital", "cantonment", "pallavare"
            )
            if (blacklist.any { lower.contains(it) }) return true
            if (lower == "auto" || lower == "uber" || lower == "trip radar" || lower == "accept") return true
            return false
        }

        // 1. Distance Extraction (Locate Pickup KM and Drop KM anchors)
        val kmRegex = Regex("""([0-9]+(?:\.[0-9]+)?)\s*(?:km[a-z]?|m)\b""", RegexOption.IGNORE_CASE)
        var pickupDistIdx = -1
        var dropDistIdx = -1
        var pickupKm = -1f
        var dropKm = -1f

        for ((index, line) in sortedLines.withIndex()) {
            val cleaned = line.replace(Regex("""(\d+)\.,(\d+)"""), "$1.$2").replace(Regex("""(\d+),(\d+)"""), "$1.$2")
            val match = kmRegex.find(cleaned)
            if (match != null) {
                val num = match.groupValues[1].toFloatOrNull() ?: continue
                val unit = match.value.lowercase()
                val dist = if (unit.endsWith("m") && !unit.contains("km")) num / 1000f else num
                if (pickupDistIdx == -1) {
                    pickupDistIdx = index
                    pickupKm = dist
                } else if (dropDistIdx == -1) {
                    dropDistIdx = index
                    dropKm = dist
                    break
                }
            }
        }

        // 2. Fare Extraction (handles ₹ OCR misreads like Z/T/F/R/Rs/? while ignoring /km, ratings, PIN codes)
        fun isNonFareLine(line: String): Boolean {
            val t = line.trim()
            val lower = t.lowercase()
            if (t.isEmpty()) return true
            if (lower.contains("/km") || lower.contains("est") || lower.contains("min") ||
                lower.contains("km") || lower.contains("rating")) return true
            if (t.matches(Regex("""^\d{6}$"""))) return true // 6-digit PIN code
            if (t.matches(Regex("""^[1-5]\.\d{1,2}$"""))) return true // driver rating (e.g. 4.71)
            return false
        }

        val nonRateLines = sortedLines.filterNot(::isNonFareLine)
        val currencyPrefixLineRegex = Regex("""^(?:₹|rs\.?|[ZzTtFfRr?])\s*([1-9][0-9]{1,4}(?:\.[0-9]+)?)$""", RegexOption.IGNORE_CASE)
        val standardFareRegex = Regex("""(?:₹|rs\.?)\s*([0-9]+(?:\.[0-9]+)?)""", RegexOption.IGNORE_CASE)
        var ocrFare = -1f

        for (line in nonRateLines) {
            val m = currencyPrefixLineRegex.find(line.trim())
            if (m != null) {
                val valNum = m.groupValues[1].toFloatOrNull()
                if (valNum != null && valNum in 15f..5000f) {
                    ocrFare = valNum
                    break
                }
            }
        }

        if (ocrFare <= 0f) {
            val filteredText = nonRateLines.joinToString("\n")
            val parsed = standardFareRegex.find(filteredText)?.groupValues?.get(1)?.toFloatOrNull()
            if (parsed != null && parsed in 15f..5000f) {
                ocrFare = parsed
            }
        }

        if (ocrFare <= 0f) {
            val paymentIdx = sortedLines.indexOfFirst {
                it.contains("payment", ignoreCase = true) || it.contains("cash", ignoreCase = true)
            }
            if (paymentIdx > 0) {
                for (offset in 1..2) {
                    val idx = paymentIdx - offset
                    if (idx < 0) break
                    val candidate = sortedLines[idx].trim()
                    if (isNonFareLine(candidate)) continue
                    val hadExplicitPrefix = candidate.matches(Regex("""^(?:₹|rs\.?|[ZzTtFfRr?]).*""", RegexOption.IGNORE_CASE))
                    val numStr = candidate.replace(Regex("""^(?:₹|rs\.?|[ZzTtFfRr?])?\s*""", RegexOption.IGNORE_CASE), "")
                    val num = numStr.toFloatOrNull()
                    if (num != null && num in 15f..5000f) {
                        if (!hadExplicitPrefix && candidate.startsWith("7") && num in 720f..799f &&
                            (dropKm in 0f..15f || rawText.contains("Auto", ignoreCase = true))) {
                            ocrFare = (num - 700f).coerceAtLeast(30f)
                        } else {
                            ocrFare = num
                        }
                        break
                    }
                }
            }
        }

        if (ocrFare <= 0f) {
            val fareLineRegex = Regex("""^[₹FfTtZzRr?7]?\s*([1-9][0-9]{1,4}(?:\.[0-9]+)?)$""")
            for (line in nonRateLines) {
                val trimmedLine = line.trim()
                val m = fareLineRegex.find(trimmedLine)
                if (m != null) {
                    val valNum = m.groupValues[1].toFloatOrNull() ?: continue
                    if (valNum in 30f..3000f) {
                        val hadExplicitPrefix = trimmedLine.matches(Regex("""^(?:₹|rs\.?|[ZzTtFfRr?]).*""", RegexOption.IGNORE_CASE))
                        if (!hadExplicitPrefix && trimmedLine.startsWith("7") && valNum in 720f..799f &&
                            (dropKm in 0f..15f || rawText.contains("Auto", ignoreCase = true))) {
                            ocrFare = valNum - 700f
                        } else {
                            ocrFare = valNum
                        }
                        break
                    }
                }
            }
        }

        // 3. Extract Pickup & Drop Addresses
        val pickupLines = mutableListOf<String>()
        if (pickupDistIdx != -1 && dropDistIdx != -1 && dropDistIdx > pickupDistIdx) {
            for (i in (pickupDistIdx + 1) until dropDistIdx) {
                val l = sortedLines[i]
                if (!isNoiseLine(l) && !l.startsWith("Includes", ignoreCase = true)) {
                    pickupLines.add(l)
                }
            }
        }
        val extractedPickup = pickupLines.joinToString(", ").replace(Regex(""",\s*,"""), ",").trim()

        val dropLines = mutableListOf<String>()
        if (dropDistIdx != -1) {
            for (i in (dropDistIdx + 1) until sortedLines.size) {
                val l = sortedLines[i]
                if (l.equals("Match", ignoreCase = true) ||
                    l.equals("Confirm", ignoreCase = true) ||
                    l.equals("Accept", ignoreCase = true) ||
                    l.equals("Tap to accept", ignoreCase = true)) break
                if (!isNoiseLine(l)) {
                    dropLines.add(l)
                }
            }
        }
        val extractedDrop = dropLines.joinToString(", ").replace(Regex(""",\s*,"""), ",").trim()

        // 4. Location Matching & Display
        val isSmartFareMode = prefs.getBoolean("uber_smartFareMode", false)
        var matchedLocation: String? = null
        var isLocationMatch = false
        var blockedDrop: String? = null
        val displayLocation = if (extractedDrop.isNotEmpty()) extractedDrop else (if (extractedPickup.isNotEmpty()) extractedPickup else "Uber Ride")

        if (isSmartFareMode) {
            if (ocrFare > 0f) {
                blockedDrop = findBlockedDropMatch(extractedDrop, rawText, prefs)
                if (blockedDrop != null) {
                    isLocationMatch = false
                    matchedLocation = null
                    Log.d(TAG, "[UBER OCR] Smart Fare blocked drop matched: '$blockedDrop'")
                } else {
                    isLocationMatch = true
                    matchedLocation = displayLocation
                }
            }
        } else {
            matchedLocation = targetLocations.firstOrNull { loc ->
                loc.isNotBlank() && (extractedDrop.contains(loc.trim(), ignoreCase = true) || rawText.contains(loc.trim(), ignoreCase = true))
            }
            if (matchedLocation != null) {
                isLocationMatch = true
            }
        }

        // 5. Distance & Price Range Checks (reads Global Filters, falls back to uber settings)
        val pickupMin = prefs.getFloat("global_pickup_min", prefs.getFloat("pickup_min_uber", 0.0f))
        val pickupMax = prefs.getFloat("global_pickup_max", prefs.getFloat("pickup_max_uber", 5.0f))
        val dropMin = prefs.getFloat("global_drop_min", prefs.getFloat("drop_min_uber", 0.0f))
        val dropMax = prefs.getFloat("global_drop_max", prefs.getFloat("drop_max_uber", 50.0f))
        val priceMin = prefs.getFloat("global_price_min", prefs.getFloat("price_min_uber", 0.0f))
        val priceMax = prefs.getFloat("global_price_max", prefs.getFloat("price_max_uber", 1500.0f))

        val isPickupInRange = pickupKm == -1f || (pickupKm in pickupMin..pickupMax)
        val isDropInRange = dropKm == -1f || (dropKm in dropMin..dropMax)
        val isPriceInRange = if (isSmartFareMode) {
            ocrFare > 0f && (ocrFare in priceMin..priceMax)
        } else {
            ocrFare == -1f || (ocrFare in priceMin..priceMax)
        }

        val isMatch = isLocationMatch && isPickupInRange && isDropInRange && isPriceInRange

        Log.d(TAG, "[UBER OCR] Global Filters -> Ride(P: ${pickupKm}km, D: ${dropKm}km, Fare: ₹$ocrFare) vs Limits(P: $pickupMin..$pickupMax, D: $dropMin..$dropMax, Price: ₹$priceMin..₹$priceMax) => pickupInRange=$isPickupInRange, dropInRange=$isDropInRange, priceInRange=$isPriceInRange, isMatch=$isMatch")
        Log.d(
            UBER_DEBUG_TAG,
            "OCR_RESULT: P=${pickupKm}km D=${dropKm}km Fare=₹$ocrFare pickup='$extractedPickup' drop='$extractedDrop' locMatch=$isLocationMatch pOk=$isPickupInRange dOk=$isDropInRange prOk=$isPriceInRange isMatch=$isMatch adb=${AdbManager.isConnected}"
        )

        val pStr = if (pickupKm >= 0) "${pickupKm}km" else "?"
        val dStr = if (dropKm >= 0) "${dropKm}km" else "?"
        val prStr = if (ocrFare >= 0) "₹${ocrFare.toInt()}" else "?"
        val distStr = " (P: $pStr, D: $dStr, $prStr)"
        val finalLocation = displayLocation + distStr

        Handler(Looper.getMainLooper()).post {
            if (isMatch) {
                if (!AdbManager.isConnected) {
                    Log.w(TAG, "[UBER OCR] Wi-Fi ADB disconnected. Blocking simulated click for Uber safety.")
                    updateHUD("⚠️ Connect Wi-Fi ADB for Uber", "#88FF9800", true, lockDurationMs = 3000L)
                    return@post
                }

                Log.d(TAG, "[UBER OCR] MATCH FOUND! Location: '$displayLocation', Fare: $ocrFare, KM: $dropKm")
                cooldowns["com.ubercab.driver"] = System.currentTimeMillis()

                updateHUD("🎯 Uber Ride: $displayLocation", "#882979FF", true, lockDurationMs = 2500L)
                vibrateDevice()

                val total = prefs.getInt(KEY_TOTAL_ACCEPTED, 0) + 1
                prefs.edit().putInt(KEY_TOTAL_ACCEPTED, total).apply()

                saveRideHistory("Uber", finalLocation, "ACCEPTED", pickupKm, dropKm, ocrFare, -1f, extractedPickup, extractedDrop)

                val earnedFare = if (ocrFare > 0f) ocrFare.toDouble() else 0.0
                onRideAccepted?.invoke("Uber", finalLocation, earnedFare)
                updateNotification("✅ [Uber] Trip #$total Accepted → $finalLocation")

                // Click Match button
                Log.d(TAG, "[UBER OCR] Executing ADB hardware tap at (${effectiveAcceptBounds.exactCenterX()}, ${effectiveAcceptBounds.exactCenterY()})")
                AdbManager.tap(effectiveAcceptBounds.exactCenterX(), effectiveAcceptBounds.exactCenterY())
                performGestureClick(effectiveAcceptBounds)
            } else {
                Log.d(TAG, "[UBER OCR] Ride Skipped / No Match. isLocationMatch=$isLocationMatch pickupInRange=$isPickupInRange dropInRange=$isDropInRange priceInRange=$isPriceInRange fare=$ocrFare dropKm=$dropKm")

                val skipReason = if (blockedDrop != null) {
                    "Blocked Drop: $blockedDrop"
                } else if (isSmartFareMode && ocrFare > 0f && !isPriceInRange) {
                    "Fare ₹${ocrFare.toInt()} (Range: ₹${priceMin.toInt()}-₹${priceMax.toInt()})"
                } else if (!isPickupInRange || !isDropInRange) {
                    "Dist Out of Range (P:${pStr}km, D:${dStr}km)"
                } else if (!isLocationMatch) {
                    "Location Mismatch"
                } else {
                    "Uber Skip"
                }

                val hudMsg = if (blockedDrop != null) {
                    "🚫 Blocked Drop: $blockedDrop"
                } else if (isSmartFareMode && ocrFare > 0f && !isPriceInRange) {
                    "❌ Fare: ₹${ocrFare.toInt()} (Range: ₹${priceMin.toInt()}-₹${priceMax.toInt()})"
                } else if (!isPickupInRange || !isDropInRange) {
                    "❌ Dist Out of Range: P:$pStr D:$dStr"
                } else if (!isLocationMatch) {
                    "❌ Filtered: $displayLocation"
                } else {
                    "❌ Uber Skip"
                }

                updateHUD(hudMsg, "#88D32F2F", true, lockDurationMs = 3500L)
                var didDecline = performAutoDecline("com.ubercab.driver", rootInActiveWindow, null, effectiveAcceptBounds, prefs)
                if (!didDecline && prefs.getBoolean("auto_decline_enabled", false) && AdbManager.isConnected) {
                    val nowDecline = System.currentTimeMillis()
                    val lastUberDecline = declineCooldowns["com.ubercab.driver"] ?: 0L
                    if (nowDecline - lastUberDecline >= COOLDOWN_MS) {
                        val ocrDeclineBounds = findUberDeclineButtonInOcr(
                            visionText,
                            cropLeft,
                            cropTop,
                            screenWidthPx,
                            effectiveAcceptBounds
                        )
                        if (ocrDeclineBounds != null) {
                            declineCooldowns["com.ubercab.driver"] = nowDecline
                            AdbManager.tap(ocrDeclineBounds.exactCenterX(), ocrDeclineBounds.exactCenterY())
                            didDecline = true
                            Log.d(
                                UBER_DEBUG_TAG,
                                "AUTO_DECLINE_OCR_TAP ($sourceTag): mappedBounds=$ocrDeclineBounds tap=(${ocrDeclineBounds.exactCenterX().toInt()}, ${ocrDeclineBounds.exactCenterY().toInt()})"
                            )
                        }
                    }
                }
                Log.d(UBER_DEBUG_TAG, "AUTO_DECLINE_RESULT ($sourceTag): didDecline=$didDecline")
                // Always save to ride history so driver sees all detected/skipped rides in Ride History page!
                saveRideHistory("Uber", finalLocation, "SKIPPED", pickupKm, dropKm, ocrFare, -1f, extractedPickup, extractedDrop, skipReason, didDecline)
            }
        }
    }





    private val lastSavedRides = mutableMapOf<String, Long>()



    private fun saveRideHistory(

        appName: String, 

        location: String, 

        status: String,

        pickupKm: Float = -1f,

        dropKm: Float = -1f,

        fare: Float = -1f,

        tip: Float = -1f,

        pickupLocation: String = "",

        dropLocation: String = "",

        skipReason: String = "",

        autoDeclined: Boolean = false

    ) {

        val key = "$appName|$location|$status"

        val now = System.currentTimeMillis()

        val lastTime = lastSavedRides[key] ?: 0L

        

        // Ignore duplicate rides within 30 seconds

        if (now - lastTime < 30000) {

            return

        }

        lastSavedRides[key] = now

        if (appName == "Rapido") {
            Log.d(
                RAPIDO_DEBUG_TAG,
                "SAVED_HISTORY: status=$status pickupLocation='$pickupLocation' dropLocation='$dropLocation' location='$location'"
            )
        }



        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        

        if (status == "SKIPPED") {

            val ts = prefs.getInt("totalSkipped", 0) + 1

            prefs.edit().putInt("totalSkipped", ts).apply()

            onRideSkipped?.invoke(appName, location)

        } else if (status == "ACCEPTED") {

            var te = prefs.getFloat("totalEarnings", 0.0f)

            if (fare > 0) te += fare

            if (tip > 0) te += tip

            prefs.edit().putFloat("totalEarnings", te).apply()

        }



        val rideEventMap = mapOf<String, Any>(
            "timestamp" to now,
            "appName" to appName,
            "location" to location,
            "status" to status,
            "pickupKm" to pickupKm.toDouble(),
            "dropKm" to dropKm.toDouble(),
            "fare" to fare.toDouble(),
            "tip" to tip.toDouble(),
            "pickupLocation" to pickupLocation,
            "dropLocation" to dropLocation,
            "skipReason" to skipReason,
            "autoDeclined" to autoDeclined
        )
        onRideEvent?.invoke(rideEventMap)

        val historyStr = prefs.getString("ride_history", "[]") ?: "[]"

        try {

            val array = org.json.JSONArray(historyStr)

            val newObj = org.json.JSONObject().apply {

                put("timestamp", now)

                put("appName", appName)

                put("location", location)

                put("status", status)

                put("pickupKm", pickupKm.toDouble())

                put("dropKm", dropKm.toDouble())

                put("fare", fare.toDouble())

                put("tip", tip.toDouble())

                put("pickupLocation", pickupLocation)

                put("dropLocation", dropLocation)

                put("skipReason", skipReason)

                put("autoDeclined", autoDeclined)

            }

            array.put(newObj)

            val finalArray = if (array.length() > 200) {

                val temp = org.json.JSONArray()

                for (i in array.length() - 200 until array.length()) {

                    temp.put(array.get(i))

                }

                temp

            } else {

                array

            }

            prefs.edit().putString("ride_history", finalArray.toString()).apply()

        } catch (e: Exception) {

            Log.e(TAG, "Failed to save history: ${e.message}")

        }

    }



    // ─────────────────────────────────────────────────────────────────────────

    // Drop Location Extraction (Per-App Smart Logic)

    // ─────────────────────────────────────────────────────────────────────────



    private fun isNodeInCropRect(node: AccessibilityNodeInfo, cropRect: android.graphics.Rect?): Boolean {

        if (cropRect == null) return true // no crop box means read everywhere

        val nodeRect = android.graphics.Rect()

        node.getBoundsInScreen(nodeRect)

        return android.graphics.Rect.intersects(cropRect, nodeRect)

    }



    private fun extractLocations(root: AccessibilityNodeInfo, appConfig: AppConfig, cropRect: android.graphics.Rect?): Pair<String, String> {

        return when (appConfig.packageName) {

            // Azhai has explicit "Drop:" label in UI

            "com.azhai.partner" -> extractLabeledLocations(root, listOf("drop", "destination"), cropRect)

            // Uber "Trip Radar" UI — second address block is destination

            "com.ubercab.driver" -> extractGenericAddresses(root, cropRect)

            // OLA — dedicated pickup / drop label extraction

            "com.olacabs.oladriver" -> extractOlaLocations(root, cropRect)

            // Rapido — second address block with Rapido exact-match vehicle/category skip set
            "com.rapido.rider" -> extractGenericAddresses(
                root,
                cropRect,
                RAPIDO_SKIPPED_VEHICLE_KEYWORDS,
                isRapidoDebug = true
            )

            // Other apps (Uber, etc.) — unchanged

            else -> extractGenericAddresses(root, cropRect)

        }

    }



    /**
     * Dedicated OLA Location Parser:
     * OLA shows "pick up [dist] · [mins]" above the pickup address,
     * and "drop [dist] · [mins]" above the drop address.
     */
    private fun extractOlaLocations(root: AccessibilityNodeInfo, cropRect: android.graphics.Rect?): Pair<String, String> {
        val allTexts = mutableListOf<String>()
        collectTextList(root, allTexts, cropRect)

        var pickupLoc = ""
        var dropLoc = ""

        for (i in allTexts.indices) {
            val text = allTexts[i]

            // 1. Pickup address follows "pick up"
            if (pickupLoc.isEmpty() && (text.contains("pick up", ignoreCase = true) || text.contains("pickup", ignoreCase = true))) {
                for (j in i + 1 until allTexts.size) {
                    val candidate = allTexts[j].trim()
                    if (isValidAddressCandidate(candidate)) {
                        pickupLoc = candidate
                        break
                    }
                }
            }

            // 2. Drop address follows "drop"
            if (dropLoc.isEmpty() && (text.contains("drop", ignoreCase = true) || text.contains("destination", ignoreCase = true))) {
                for (j in i + 1 until allTexts.size) {
                    val candidate = allTexts[j].trim()
                    if (isValidAddressCandidate(candidate)) {
                        dropLoc = candidate
                        break
                    }
                }
            }
        }

        // Fallback to cleaned generic addresses if needed
        if (dropLoc.isEmpty() || pickupLoc.isEmpty()) {
            val fallback = extractGenericAddresses(root, cropRect, OLA_SKIPPED_VEHICLE_KEYWORDS)
            if (pickupLoc.isEmpty()) pickupLoc = fallback.first
            if (dropLoc.isEmpty()) dropLoc = fallback.second
        }

        return Pair(pickupLoc, dropLoc)
    }

    private fun isValidAddressCandidate(text: String): Boolean {
        if (text.length < 3) return false
        if (text.startsWith("₹") || text.startsWith("$")) return false
        if (text.matches(Regex(".*\\d+\\s*(km|mins|min).*", RegexOption.IGNORE_CASE))) return false
        if (text.matches(Regex("\\d+s", RegexOption.IGNORE_CASE))) return false
        if (normalizeVehicleCategoryText(text) in OLA_SKIPPED_VEHICLE_KEYWORDS) return false

        val ignoreList = listOf(
            "todo", "old to new", "new to old", "1 ride", "accept", "accept in",
            "cash", "category icon", "icon", "category", "pickup", "pick up", "drop",
            "fare", "rating", "payment", "trip radar", "match"
        )
        if (ignoreList.any { text.equals(it, ignoreCase = true) || (text.length <= 15 && text.contains(it, ignoreCase = true)) }) {
            return false
        }
        return true
    }



    /**

     * Azhai Partner UI has "Drop:" / "Destination:" labels.

     * Find the text immediately after that label.

     */

    private fun extractLabeledLocations(root: AccessibilityNodeInfo, labels: List<String>, cropRect: android.graphics.Rect?): Pair<String, String> {

        val allTexts = mutableListOf<String>()

        collectTextList(root, allTexts, cropRect)



        var dropLoc = ""

        for (i in allTexts.indices) {

            val text = allTexts[i]

            if (labels.any { text.contains(it, ignoreCase = true) }) {

                // Return next meaningful text after label

                for (j in i + 1 until allTexts.size) {

                    val next = allTexts[j]

                    if (next.isNotBlank() && next.length > 3 &&

                        !next.matches(Regex(".*\\d+\\s*(km|mins|min).*", RegexOption.IGNORE_CASE))

                    ) {

                        dropLoc = next

                        break

                    }

                }

                break

            }

        }

        

        // Find pickup as first non-drop address

        val addresses = mutableListOf<String>()

        collectAddressTexts(root, addresses, cropRect)

        val pickupLoc = addresses.firstOrNull { it != dropLoc } ?: ""

        

        return Pair(pickupLoc, dropLoc)

    }



    /**

     * Generic: collect address-like texts, return FIRST (pickup) and SECOND (destination).

     * Works for Rapido, Uber, OLA UI patterns.

     */

    private fun extractGenericAddresses(
        root: AccessibilityNodeInfo,
        cropRect: android.graphics.Rect?,
        skippedVehicleKeywords: Set<String> = emptySet(),
        isRapidoDebug: Boolean = false
    ): Pair<String, String> {

        val addresses = mutableListOf<String>()

        collectAddressTexts(root, addresses, cropRect, skippedVehicleKeywords, isRapidoDebug)

        return when {

            addresses.size >= 2 -> Pair(addresses[0], addresses[1])

            addresses.size == 1 -> Pair("", addresses[0])

            else -> Pair("", "")

        }

    }



    private fun collectAddressTexts(
        node: AccessibilityNodeInfo,
        result: MutableList<String>,
        cropRect: android.graphics.Rect?,
        skippedVehicleKeywords: Set<String> = emptySet(),
        isRapidoDebug: Boolean = false
    ) {

        val text = (node.text?.toString()?.trim() ?: node.contentDescription?.toString()?.trim()) ?: ""



        // Skip non-address texts based on patterns

        val skipKeywords = listOf(

            "accept", "match", "cash", "payment", "pickup", "drop",

            "trip radar", "on duty", "earnings", "orders", "hours","add on","Add on", "rating",

            "home", "dashboard", "booked", "compact", "traffic", "fare",

            "1 ride", "1 order", "old to new", "new to old", "km away", "distance",

            // Placeholder / UI icons
            "todo", "category icon", "icon", "category", "button", "image",

            // Rapido UI elements

            "rate card", "view rate", "know all", "searching", "refresh",

            "services", "go to", "ಗೋ ಟು", "on trip", "contact customer", "cancel my",

            "skip", "0 order", "scanning", "no order",

            // Ad / notification garbage

            "google", "installed", "open", "play store", "advertisement",

            "new feature", "update available", "notification", "allow",

            "ok got it", "dismiss", "close", "later"

        )

        val isSkippedVehicleCategory = skippedVehicleKeywords.isNotEmpty() &&
                normalizeVehicleCategoryText(text) in skippedVehicleKeywords

        val isAddress = text.length >= 3 &&
                !isSkippedVehicleCategory &&
                !text.startsWith("₹") && !text.startsWith("$") &&
                !text.contains("todo", ignoreCase = true) &&
                !text.matches(Regex(".*\\d+\\s*(km|mins|min).*", RegexOption.IGNORE_CASE)) &&
                !text.matches(Regex("\\d+s")) && // "7s" countdown
                !skipKeywords.any { text.equals(it, ignoreCase = true) || (text.length <= 18 && text.contains(it, ignoreCase = true)) }



        val inCrop = if (isAddress || (isRapidoDebug && text.isNotEmpty())) {
            isNodeInCropRect(node, cropRect)
        } else {
            false
        }

        if (isRapidoDebug && text.isNotEmpty()) {
            val rawTextVal = node.text?.toString()
            val rawDescVal = node.contentDescription?.toString()
            val srcTag = if (node.text != null) "text" else "desc"
            val codes = formatUnicodeCodePoints(text)
            val decision = when {
                !inCrop -> "SKIPPED (outside_crop)"
                isSkippedVehicleCategory -> "SKIPPED (exact_vehicle)"
                !isAddress -> "SKIPPED (noise)"
                else -> "KEPT[${result.size}]"
            }
            Log.d(
                RAPIDO_DEBUG_TAG,
                "RAW_NODE ($srcTag): '$text' (len=${text.length}, inCrop=$inCrop, rawText=${rawTextVal?.let { "'$it'" }}, rawDesc=${rawDescVal?.let { "'$it'" }}, codes=[$codes]) -> $decision"
            )
        }

        if (isAddress && inCrop) result.add(text)



        for (i in 0 until node.childCount) {

            val child = node.getChild(i) ?: continue

            try { collectAddressTexts(child, result, cropRect, skippedVehicleKeywords, isRapidoDebug) } finally { child.recycle() }

        }

    }



    private fun collectTextList(node: AccessibilityNodeInfo, result: MutableList<String>, cropRect: android.graphics.Rect?) {

        val t = node.text?.toString()?.trim() ?: node.contentDescription?.toString()?.trim()

        if (!t.isNullOrEmpty() && isNodeInCropRect(node, cropRect)) result.add(t)

        for (i in 0 until node.childCount) {

            val child = node.getChild(i) ?: continue

            try { collectTextList(child, result, cropRect) } finally { child.recycle() }

        }

    }



    private fun collectAllText(node: AccessibilityNodeInfo, sb: StringBuilder, cropRect: android.graphics.Rect?) {

        val t = node.text?.toString()?.trim() ?: node.contentDescription?.toString()?.trim()

        if (!t.isNullOrEmpty() && isNodeInCropRect(node, cropRect)) sb.append(t).append(" ")

        for (i in 0 until node.childCount) {

            val child = node.getChild(i) ?: continue

            try { collectAllText(child, sb, cropRect) } finally { child.recycle() }

        }

    }



    // ─────────────────────────────────────────────────────────────────────────

    // Find Accept / Match Button

    // ─────────────────────────────────────────────────────────────────────────



    private fun findAcceptButton(root: AccessibilityNodeInfo, keywords: List<String>, cropRect: android.graphics.Rect?): AccessibilityNodeInfo? {

        for (keyword in keywords) {

            // Method 1: By text search

            val nodes = root.findAccessibilityNodeInfosByText(keyword)

            for (node in nodes) {

                // BUG FIX: Do NOT check cropRect here! 

                // The Accept button could be outside the crop box (at the bottom of the screen).

                val nodeText = node.text?.toString()?.trim() ?: node.contentDescription?.toString()?.trim() ?: ""

                if (nodeText.contains(keyword, ignoreCase = true)) {

                    var current: AccessibilityNodeInfo? = node

                    while (current != null) {

                        if (current.isClickable && current.isEnabled) return current

                        current = current.parent

                    }

                }

                node.recycle()

            }

            // Method 2: Full traversal

            // Pass null for cropRect so it searches the entire screen for the button

            val found = findClickableWithKeyword(root, keyword, null)

            if (found != null) return found

        }

        return null

    }

    private fun isUberOfferButtonText(candidate: String, keywords: List<String>): Boolean {
        val lower = candidate.trim().replace(Regex("\\s+"), " ").lowercase()
        if (lower.isEmpty()) return false

        val excludedPhrases = listOf(
            "confirm pickup", "confirm arrival", "confirm dropoff", "confirm drop-off",
            "confirm drop off", "confirm cash", "confirm stop", "confirm ride",
            "confirm trip", "confirm location", "finding a match", "no trips to match",
            "acceptance rate", "accept terms", "auto-accept", "auto accept"
        )
        if (excludedPhrases.any { lower.contains(it) }) return false

        return keywords.any { kw ->
            lower == kw || lower.matches(Regex("^${Regex.escape(kw)}\\s*[•\\-(]?\\s*\\d+\\s*s\\)?$"))
        }
    }

    private fun findUberAcceptNode(
        root: AccessibilityNodeInfo,
        keywords: List<String>
    ): Pair<AccessibilityNodeInfo, Boolean>? {
        val screenH = resources.displayMetrics.heightPixels
        val minBottomY = (screenH * 0.35f).toInt()
        val rect = android.graphics.Rect()

        fun findMatchingNode(node: AccessibilityNodeInfo): Pair<AccessibilityNodeInfo, Boolean>? {
            if (!node.isVisibleToUser) return null

            val rawText = node.text?.toString()?.trim().orEmpty()
            val rawDesc = node.contentDescription?.toString()?.trim().orEmpty()
            val matched = isUberOfferButtonText(rawText, keywords) || isUberOfferButtonText(rawDesc, keywords)

            if (matched) {
                var current: AccessibilityNodeInfo? = node
                while (current != null) {
                    if (current.isClickable && current.isEnabled && current.isVisibleToUser) {
                        current.getBoundsInScreen(rect)
                        if (rect.width() > 40 && rect.height() > 20 && rect.bottom > minBottomY) {
                            return Pair(current, false)
                        }
                    }
                    current = current.parent
                }

                node.getBoundsInScreen(rect)
                if (rect.width() > 40 && rect.height() > 20 && rect.bottom > minBottomY) {
                    return Pair(node, true)
                }
            }

            for (i in 0 until node.childCount) {
                val child = node.getChild(i) ?: continue
                val res = findMatchingNode(child)
                if (res != null) {
                    if (res.first != child) {
                        try { child.recycle() } catch (_: Exception) {}
                    }
                    return res
                }
                try { child.recycle() } catch (_: Exception) {}
            }
            return null
        }

        return findMatchingNode(root)
    }

    private fun dumpUberBottomNodes(root: AccessibilityNodeInfo) {
        val screenH = resources.displayMetrics.heightPixels
        val minBottomY = (screenH * 0.35f).toInt()
        val rect = android.graphics.Rect()
        val entries = mutableListOf<String>()

        fun walk(node: AccessibilityNodeInfo) {
            if (entries.size >= 25) return
            val t = node.text?.toString()?.trim().orEmpty()
            val d = node.contentDescription?.toString()?.trim().orEmpty()
            if (t.isNotEmpty() || d.isNotEmpty() || node.isClickable) {
                node.getBoundsInScreen(rect)
                if (rect.bottom >= minBottomY) {
                    val cls = node.className?.toString()?.substringAfterLast('.') ?: "?"
                    entries.add(
                        "[${entries.size}] vis=${node.isVisibleToUser} clk=${node.isClickable} cls=$cls rect=[${rect.left},${rect.top},${rect.right},${rect.bottom}] text='${t.take(40)}' desc='${d.take(40)}'"
                    )
                }
            }
            for (i in 0 until node.childCount) {
                if (entries.size >= 25) break
                val child = node.getChild(i) ?: continue
                try {
                    walk(child)
                } finally {
                    try { child.recycle() } catch (_: Exception) {}
                }
            }
        }

        walk(root)
        if (entries.isEmpty()) {
            Log.d(UBER_DEBUG_TAG, "BOTTOM_DUMP: 0 nodes with text/desc/clickable below Y=$minBottomY (screenH=$screenH)")
        } else {
            Log.d(UBER_DEBUG_TAG, "BOTTOM_DUMP (${entries.size} nodes, screenH=$screenH):\n${entries.joinToString("\n")}")
        }
    }

    private fun isUberIdleScreen(root: AccessibilityNodeInfo): Boolean {
        val idleMarkers = listOf(
            "you're online", "you\u2019re online", "trip radar",
            "go offline", "preferences", "agenda",
            "finding trips", "looking for trips"
        )

        fun hasIdleMarker(node: AccessibilityNodeInfo): Boolean {
            if (node.isVisibleToUser) {
                val t = node.text?.toString()?.trim()?.lowercase().orEmpty()
                val d = node.contentDescription?.toString()?.trim()?.lowercase().orEmpty()
                if ((t.isNotEmpty() && idleMarkers.any { t.contains(it) }) ||
                    (d.isNotEmpty() && idleMarkers.any { d.contains(it) })) {
                    return true
                }
            }
            for (i in 0 until node.childCount) {
                val child = node.getChild(i) ?: continue
                val found = try {
                    hasIdleMarker(child)
                } finally {
                    try { child.recycle() } catch (_: Exception) {}
                }
                if (found) return true
            }
            return false
        }

        return hasIdleMarker(root)
    }

    private fun checkAndTriggerUberOverlayOcr(
        eventPkg: String,
        now: Long,
        prefs: android.content.SharedPreferences
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.LOLLIPOP) return
        if (!prefs.getBoolean("enabled_uber", false)) return
        if (isUberOcrRunning.get()) return
        if (now - lastUberOcrScanMs < UBER_OCR_THROTTLE_MS) return

        val lastUberClick = cooldowns["com.ubercab.driver"] ?: 0L
        if (now - lastUberClick < COOLDOWN_MS) return

        val isFreeByAdmin = prefs.getBoolean("isFreeByAdmin", false)
        val subscriptionExpiryMs = prefs.getLong("subscriptionExpiryMs", 0L)
        val isAppPurchased = prefs.getBoolean("isAppPurchased", false)
        val hasActiveSub = isFreeByAdmin ||
            (if (subscriptionExpiryMs > 0L) subscriptionExpiryMs > now else isAppPurchased)
        if (!hasActiveSub) return

        val globalLocationsStr = prefs.getString("global_active_locations", "") ?: ""
        val targetLocations = globalLocationsStr.split(",")
            .map { it.trim() }
            .filter { it.isNotEmpty() }
        val isSmartFareMode = prefs.getBoolean("uber_smartFareMode", false)
        if (!isSmartFareMode && targetLocations.isEmpty()) return

        val dm = resources.displayMetrics
        val minWidth = (dm.widthPixels * 0.50f).toInt()
        val minHeight = (dm.heightPixels * 0.20f).toInt()
        val winRect = android.graphics.Rect()
        var triggerBounds: android.graphics.Rect? = null

        val allWindows = try { windows } catch (_: Exception) { null } ?: return
        for (w in allWindows) {
            try {
                w.getBoundsInScreen(winRect)
                if (winRect.width() <= minWidth || winRect.height() <= minHeight) continue
                val r = try { w.root } catch (_: Exception) { null } ?: continue
                val isValidOverlay = try {
                    r.packageName?.toString() == "com.ubercab.driver" && !isUberIdleScreen(r)
                } finally {
                    try { r.recycle() } catch (_: Exception) {}
                }
                if (isValidOverlay) {
                    triggerBounds = android.graphics.Rect(winRect)
                    break
                }
            } catch (_: Exception) {}
        }

        if (triggerBounds != null) {
            lastUberOcrScanMs = now
            Log.d(UBER_DEBUG_TAG, "OVERLAY_POPUP_TRIGGER: eventPkg=$eventPkg winBounds=$triggerBounds")
            runUberOcrFallback(null, targetLocations, prefs, now, "OVERLAY_POPUP")
        }
    }

    private fun checkAndTriggerNammaYatriOverlay(
        eventPkg: String,
        now: Long,
        prefs: android.content.SharedPreferences
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.LOLLIPOP) return
        if (!prefs.getBoolean("enabled_nammayatri", false)) return

        val lastClick = cooldowns[NAMMA_YATRI_PKG] ?: 0L
        if (now - lastClick < COOLDOWN_MS) return

        val isFreeByAdmin = prefs.getBoolean("isFreeByAdmin", false)
        val subscriptionExpiryMs = prefs.getLong("subscriptionExpiryMs", 0L)
        val isAppPurchased = prefs.getBoolean("isAppPurchased", false)
        val hasActiveSub = isFreeByAdmin ||
            (if (subscriptionExpiryMs > 0L) subscriptionExpiryMs > now else isAppPurchased)
        if (!hasActiveSub) return

        val globalLocationsStr = prefs.getString("global_active_locations", "") ?: ""
        val targetLocations = globalLocationsStr.split(",")
            .map { it.trim() }
            .filter { it.isNotEmpty() }
        val isSmartFareMode = prefs.getBoolean("nammayatri_smartFareMode", false)
        if (!isSmartFareMode && targetLocations.isEmpty()) return

        val nyConfig = APP_CONFIGS.find { it.packageName == NAMMA_YATRI_PKG } ?: return
        val allWindows = try { windows } catch (_: Exception) { null } ?: return
        val nyRoots = mutableListOf<AccessibilityNodeInfo>()

        for (w in allWindows) {
            val r = try { w.root } catch (_: Exception) { null } ?: continue
            if (r.packageName?.toString() == NAMMA_YATRI_PKG) {
                nyRoots.add(r)
            } else {
                try { r.recycle() } catch (_: Exception) {}
            }
        }
        if (nyRoots.isEmpty()) return

        if (shouldLogNammaYatri(now, lastNammaYatriEventLogMs)) {
            lastNammaYatriEventLogMs = now
            Log.d(
                NAMMA_YATRI_DEBUG_TAG,
                "OVERLAY_SCAN eventPkg=$eventPkg nyWindows=${nyRoots.size} smartFare=$isSmartFareMode targets=${targetLocations.size}"
            )
        }

        for (r in nyRoots) {
            try {
                processRideRequest(r, nyConfig, targetLocations, now, prefs, null)
                if ((cooldowns[NAMMA_YATRI_PKG] ?: 0L) == now) break
            } catch (e: Exception) {
                Log.e(NAMMA_YATRI_DEBUG_TAG, "Overlay process error: ${e.message}")
            } finally {
                try { r.recycle() } catch (_: Exception) {}
            }
        }
    }



    private fun findTextNodeWithKeyword(root: AccessibilityNodeInfo, keywords: List<String>, cropRect: android.graphics.Rect?): AccessibilityNodeInfo? {

        for (keyword in keywords) {

            val nodes = root.findAccessibilityNodeInfosByText(keyword)

            for (node in nodes) {

                val nodeText = node.text?.toString()?.trim() ?: node.contentDescription?.toString()?.trim() ?: ""

                if (nodeText.contains(keyword, ignoreCase = true)) {

                    return node // Found the text, don't care if it's clickable

                }

                node.recycle()

            }

            

            // Full traversal for text if findAccessibilityNodeInfosByText fails

            val found = findNodeWithText(root, keyword, cropRect)

            if (found != null) return found

        }

        return null

    }



    private fun findNodeWithText(node: AccessibilityNodeInfo, keyword: String, cropRect: android.graphics.Rect?): AccessibilityNodeInfo? {

        val text = node.text?.toString()?.trim() ?: node.contentDescription?.toString()?.trim() ?: ""

        if (text.contains(keyword, ignoreCase = true)) {

            return node

        }

        for (i in 0 until node.childCount) {

            val child = node.getChild(i) ?: continue

            val result = findNodeWithText(child, keyword, cropRect)

            if (result != null) return result

        }

        return null

    }



    private fun executeAdbTap(x: Float, y: Float) {
        Thread {
            try {
                val process = Runtime.getRuntime().exec(arrayOf("sh", "-c", "input tap ${x.toInt()} ${y.toInt()}"))
                process.waitFor()
                Log.d(TAG, "ADB tap executed: input tap ${x.toInt()} ${y.toInt()}")
            } catch (e: Exception) {
                Log.d(TAG, "Direct local shell tap fallback: ${e.message}")
            }
        }.start()
    }

    private fun executeAdbSwipe(startX: Float, startY: Float, endX: Float, endY: Float) {
        Thread {
            try {
                val process = Runtime.getRuntime().exec(arrayOf("sh", "-c", "input swipe ${startX.toInt()} ${startY.toInt()} ${endX.toInt()} ${endY.toInt()} 300"))
                process.waitFor()
                Log.d(TAG, "ADB swipe executed: input swipe $startX $startY $endX $endY 300")
            } catch (e: Exception) {
                Log.d(TAG, "Direct local shell swipe fallback: ${e.message}")
            }
        }.start()
    }

    private fun clickRapidoAcceptNodeFromActiveWindow(keywords: List<String>) {
        try {
            val activeRoot = rootInActiveWindow ?: return
            try {
                val btn = findAcceptButton(activeRoot, keywords, null)
                if (btn != null) {
                    btn.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                    btn.recycle()
                }
            } finally {
                activeRoot.recycle()
            }
        } catch (e: Exception) {
            Log.e(TAG, "[RAPIDO] Node click error: ${e.message}")
        }
    }

    /**
     * Fires 3 rapid touch taps at (clickX, clickY) inside a single GestureDescription
     * so taps never cancel each other and execute with zero IPC gap.
     */
    private fun performTripleGestureClick(clickX: Float, clickY: Float) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return

        val gestureBuilder = android.accessibilityservice.GestureDescription.Builder()
        val strokeDurationMs = 10L
        val strokeIntervalMs = 16L // 10ms tap + 6ms gap

        for (i in 0 until 3) {
            val jitterX = if (i == 0) 0f else (-2..2).random().toFloat()
            val jitterY = if (i == 0) 0f else (-2..2).random().toFloat()
            val x = clickX + jitterX
            val y = clickY + jitterY
            val path = android.graphics.Path().apply {
                moveTo(x, y)
                lineTo(x + 1f, y + 1f)
            }
            val startTime = i * strokeIntervalMs
            gestureBuilder.addStroke(
                android.accessibilityservice.GestureDescription.StrokeDescription(
                    path,
                    startTime,
                    strokeDurationMs
                )
            )
        }

        val callback = object : GestureResultCallback() {
            override fun onCompleted(gestureDescription: android.accessibilityservice.GestureDescription?) {
                Log.d(TAG, "[RAPIDO] 3x Gesture click completed at ($clickX, $clickY)")
            }
            override fun onCancelled(gestureDescription: android.accessibilityservice.GestureDescription?) {
                Log.w(TAG, "[RAPIDO] 3x Gesture click cancelled at ($clickX, $clickY)")
            }
        }

        dispatchGesture(gestureBuilder.build(), callback, null)
    }

    /**
     * Rapido 3x rapid-accept burst:
     * 1. Immediate Accessibility ACTION_CLICK (+2 fast follow-ups at +16ms, +32ms if still visible)
     * 2. Atomic 3x touch gesture burst (0ms, 16ms, 32ms)
     * 3. Non-blocking ADB 3x tap if connected
     */
    private fun performRapidoTripleClick(
        clickX: Float,
        clickY: Float,
        liveAcceptButton: AccessibilityNodeInfo?,
        keywords: List<String>
    ) {
        // 1. Accessibility Node Click #1 (directly on live node when 0ms inline)
        if (liveAcceptButton != null) {
            try {
                liveAcceptButton.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            } catch (e: Exception) {
                Log.e(TAG, "[RAPIDO] Direct node click error: ${e.message}")
            }
        } else {
            clickRapidoAcceptNodeFromActiveWindow(keywords)
        }

        // 2. Atomic 3x Real Touch Gesture Clicks (0ms, +16ms, +32ms)
        performTripleGestureClick(clickX, clickY)

        // 3. Non-blocking ADB 3x hardware taps
        if (AdbManager.isConnected) {
            AdbManager.tapTripleAsync(clickX, clickY)
        }

        // 4. Follow-up Accessibility Node Clicks #2 and #3 (no-op if popup already closed)
        rapidoClickHandler.postDelayed({ clickRapidoAcceptNodeFromActiveWindow(keywords) }, 16L)
        rapidoClickHandler.postDelayed({ clickRapidoAcceptNodeFromActiveWindow(keywords) }, 32L)
    }

    private fun performGestureClick(bounds: android.graphics.Rect) {

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {

            // Add slight random coordinate jitter (+/- 4px) to simulate natural human finger touch
            val jitterX = (-4..4).random().toFloat()
            val jitterY = (-4..4).random().toFloat()
            val x = bounds.exactCenterX() + jitterX
            val y = bounds.exactCenterY() + jitterY

            executeAdbTap(x, y)

            val path = android.graphics.Path()

            path.moveTo(x, y)

            path.lineTo(x + 1f, y + 1f) // Required for Android to generate MotionEvent ACTION_DOWN & ACTION_UP!

            val gestureBuilder = android.accessibilityservice.GestureDescription.Builder()

            // 40ms duration for crisp and snappy touch event
            gestureBuilder.addStroke(android.accessibilityservice.GestureDescription.StrokeDescription(path, 0, 40))

            val callback = object : GestureResultCallback() {
                override fun onCompleted(gestureDescription: android.accessibilityservice.GestureDescription?) {
                    Log.d(TAG, "Gesture click completed at ($x, $y)")
                }
                override fun onCancelled(gestureDescription: android.accessibilityservice.GestureDescription?) {
                    Log.w(TAG, "Gesture click cancelled by system at ($x, $y)")
                }
            }

            dispatchGesture(gestureBuilder.build(), callback, null)

        }

    }

    /**
     * Safely auto-declines an unmatched ride popup when `auto_decline_enabled` is ON.
     * Strictly verifies node identity, bounds separation (>= 10px from Accept), and cooldown
     * so it can never accidentally tap the Accept button.
     */
    private fun performAutoDecline(
        packageName: String,
        root: AccessibilityNodeInfo?,
        acceptButton: AccessibilityNodeInfo?,
        acceptBounds: android.graphics.Rect,
        prefs: android.content.SharedPreferences
    ): Boolean {
        if (!prefs.getBoolean("auto_decline_enabled", false)) return false
        if (root == null) return false
        if (acceptButton != null && !acceptButton.isVisibleToUser) return false

        val isSupported = packageName == "com.rapido.rider" ||
            packageName == "com.olacabs.oladriver" ||
            packageName == "com.ubercab.driver" ||
            packageName == "com.theporter.android.driverapp" ||
            packageName == NAMMA_YATRI_PKG
        if (!isSupported) return false

        val now = System.currentTimeMillis()
        val lastDecline = declineCooldowns[packageName] ?: 0L
        if (now - lastDecline < COOLDOWN_MS) {
            Log.d(TAG, "[AUTO-DECLINE] $packageName in cooldown, skipping decline.")
            return false
        }

        // Ola & Uber require Wi-Fi ADB hardware tap for safety
        if ((packageName == "com.olacabs.oladriver" || packageName == "com.ubercab.driver") && !AdbManager.isConnected) {
            Log.w(TAG, "[AUTO-DECLINE] Wi-Fi ADB disconnected for $packageName; skipping auto-decline.")
            return false
        }

        val paddedAccept = android.graphics.Rect(acceptBounds).apply { inset(-10, -10) }
        val match = findDeclineNode(root, packageName, acceptBounds, paddedAccept) ?: run {
            Log.d(TAG, "[AUTO-DECLINE] Decline button not found with 100% certainty for $packageName.")
            return false
        }

        val declineNode = match.first
        val declineBounds = match.second

        // Final safety check before clicking
        if (!declineNode.isVisibleToUser || android.graphics.Rect.intersects(paddedAccept, declineBounds)) {
            Log.w(TAG, "[AUTO-DECLINE] Safety check failed for $packageName at $declineBounds")
            return false
        }

        declineCooldowns[packageName] = now
        Log.d(TAG, "[AUTO-DECLINE] Clicking decline for $packageName at $declineBounds")

        if (packageName == "com.olacabs.oladriver" || packageName == "com.ubercab.driver") {
            // Ola & Uber: Direct Wi-Fi ADB tap (no redundant ACTION_CLICK)
            AdbManager.tap(declineBounds.exactCenterX(), declineBounds.exactCenterY())
            return true
        }

        // Rapido & Porter: Try ACTION_CLICK first; only fall back to gesture click if ACTION_CLICK returns false
        var actionClicked = false
        if (declineNode.isClickable) {
            actionClicked = declineNode.performAction(AccessibilityNodeInfo.ACTION_CLICK)
        } else {
            val parent = declineNode.parent
            if (parent != null && parent.isClickable) {
                val parentBounds = android.graphics.Rect()
                parent.getBoundsInScreen(parentBounds)
                if (!android.graphics.Rect.intersects(paddedAccept, parentBounds)) {
                    actionClicked = parent.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                }
            }
        }

        if (!actionClicked) {
            Log.d(TAG, "[AUTO-DECLINE] ACTION_CLICK returned false for $packageName, falling back to gesture click.")
            performGestureClick(declineBounds)
        }
        return true
    }

    private fun findDeclineNode(
        root: AccessibilityNodeInfo,
        packageName: String,
        acceptBounds: android.graphics.Rect,
        paddedAccept: android.graphics.Rect
    ): Pair<AccessibilityNodeInfo, android.graphics.Rect>? {
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)
        val acceptBlacklist = listOf("accept", "match", "confirm", "swipe", "book")
        val rapidoKeywords = listOf("-", "−", "minus", "skip", "close", "decline", "cancel", "dismiss", "reject")
        val genericCloseKeywords = listOf("close", "decline", "cancel", "dismiss", "reject", "skip")

        var fallbackRapidoIcon: Pair<AccessibilityNodeInfo, android.graphics.Rect>? = null
        var fallbackNammaYatriClose: Pair<AccessibilityNodeInfo, android.graphics.Rect>? = null

        while (queue.isNotEmpty()) {
            val node = queue.removeFirst()
            for (i in 0 until node.childCount) {
                node.getChild(i)?.let { queue.add(it) }
            }

            if (!node.isVisibleToUser) continue

            val text = node.text?.toString()?.trim()?.lowercase() ?: ""
            val desc = node.contentDescription?.toString()?.trim()?.lowercase() ?: ""
            val resId = node.viewIdResourceName?.lowercase() ?: ""

            // Never click anything whose label resembles Accept
            if (acceptBlacklist.any { text.contains(it) || desc.contains(it) }) continue

            val nodeBounds = android.graphics.Rect()
            node.getBoundsInScreen(nodeBounds)
            if (nodeBounds.isEmpty || nodeBounds.width() <= 0 || nodeBounds.height() <= 0) continue

            // Must be strictly separated (>= 10px) from the Accept button
            if (android.graphics.Rect.intersects(paddedAccept, nodeBounds)) continue

            when (packageName) {
                "com.rapido.rider" -> {
                    val isLeftOfAccept = nodeBounds.right <= acceptBounds.left - 10
                    val isVerticallyAligned = nodeBounds.bottom > acceptBounds.top - 40 &&
                        nodeBounds.top < acceptBounds.bottom + 40
                    if (!isLeftOfAccept || !isVerticallyAligned) continue

                    val matchesKeyword = rapidoKeywords.any { kw ->
                        text == kw || desc == kw ||
                            (kw.length > 1 && (text.contains(kw) || desc.contains(kw) || resId.contains(kw)))
                    }
                    if (matchesKeyword) {
                        return Pair(node, nodeBounds)
                    }
                    if (fallbackRapidoIcon == null && node.isClickable &&
                        nodeBounds.width() in 30..260 && nodeBounds.height() in 30..260
                    ) {
                        fallbackRapidoIcon = Pair(node, nodeBounds)
                    }
                }
                "com.olacabs.oladriver" -> {
                    val isLeftOfAccept = nodeBounds.right <= acceptBounds.left - 10 ||
                        nodeBounds.centerX() < acceptBounds.centerX() - 40
                    if (!isLeftOfAccept) continue

                    val matches = text == "x" || text == "×" || desc == "x" || desc == "×" ||
                        genericCloseKeywords.any { kw ->
                            text.contains(kw) || desc.contains(kw) || resId.contains(kw)
                        }
                    if (matches) return Pair(node, nodeBounds)
                }
                "com.ubercab.driver" -> {
                    val matches = text == "x" || text == "×" || desc == "x" || desc == "×" ||
                        genericCloseKeywords.any { kw ->
                            text.contains(kw) || desc.contains(kw) || resId.contains(kw)
                        }
                    if (matches) return Pair(node, nodeBounds)
                }
                "com.theporter.android.driverapp" -> {
                    val isBelowAccept = nodeBounds.top >= acceptBounds.bottom + 4
                    if (!isBelowAccept) continue

                    if (text == "skip" || desc == "skip" || text.contains("skip") || desc.contains("skip")) {
                        return Pair(node, nodeBounds)
                    }
                }
                NAMMA_YATRI_PKG -> {
                    val isAboveCardBottom = nodeBounds.bottom < acceptBounds.top
                    if (!isAboveCardBottom) continue

                    val matchesClose = text == "x" || text == "×" || text == "✕" ||
                        desc == "x" || desc == "×" || desc == "✕" ||
                        listOf("close", "dismiss", "cancel", "reject", "decline", "skip").any { kw ->
                            desc.contains(kw) || text.contains(kw) || resId.contains(kw)
                        }
                    if (matchesClose) {
                        var clickableTarget: AccessibilityNodeInfo? = node
                        while (clickableTarget != null && !clickableTarget.isClickable) {
                            clickableTarget = clickableTarget.parent
                        }
                        return Pair(clickableTarget ?: node, nodeBounds)
                    }
                    val isTopRight = nodeBounds.centerX() >= acceptBounds.centerX()
                    if (isTopRight && fallbackNammaYatriClose == null && node.isClickable &&
                        nodeBounds.width() in 36..220 && nodeBounds.height() in 36..220 &&
                        (text.isEmpty() || text == "×" || text == "✕" || text == "x")
                    ) {
                        fallbackNammaYatriClose = Pair(node, nodeBounds)
                    }
                }
            }
        }
        return when (packageName) {
            "com.rapido.rider" -> fallbackRapidoIcon
            NAMMA_YATRI_PKG -> fallbackNammaYatriClose
            else -> null
        }
    }

    /**
     * Checks whether the ride's drop location matches any entry in the driver's
     * Avoid Drop Locations list (only active when `avoid_drop_enabled` is true).
     */
    private fun findBlockedDropMatch(
        dropText: String,
        rawFallbackText: String?,
        prefs: android.content.SharedPreferences
    ): String? {
        if (!prefs.getBoolean("avoid_drop_enabled", false)) return null
        val target = if (dropText.isNotBlank()) dropText else (rawFallbackText ?: "")
        if (target.isBlank()) return null

        val jsonStr = prefs.getString("avoid_drop_locations", "[]") ?: "[]"
        return try {
            val array = org.json.JSONArray(jsonStr)
            for (i in 0 until array.length()) {
                val loc = array.optString(i, "").trim()
                if (loc.isNotEmpty() && target.contains(loc, ignoreCase = true)) {
                    return loc
                }
            }
            null
        } catch (e: Exception) {
            Log.e(TAG, "Failed to parse avoid_drop_locations: ${e.message}")
            null
        }
    }



    private data class PorterRideData(
        val pickupText: String,
        val dropText: String,
        val pickupKm: Float,
        val dropKm: Float,
        val fare: Float
    )

    private fun findPorterSliderNodeAndBounds(
        root: AccessibilityNodeInfo,
        keywords: List<String>,
        cropRect: android.graphics.Rect?
    ): Pair<AccessibilityNodeInfo, android.graphics.Rect>? {
        val textNode = findTextNodeWithKeyword(root, keywords, cropRect)
            ?: findAcceptButton(root, keywords, cropRect)
            ?: return null

        val dm = resources.displayMetrics
        val screenW = dm.widthPixels
        val screenH = dm.heightPixels

        val bestBounds = android.graphics.Rect()
        textNode.getBoundsInScreen(bestBounds)

        var currentParent = textNode.parent
        var depth = 0
        while (currentParent != null && depth < 4) {
            val pRect = android.graphics.Rect()
            currentParent.getBoundsInScreen(pRect)
            if (currentParent.isVisibleToUser &&
                pRect.width() > bestBounds.width() &&
                pRect.width() >= (screenW * 0.55f).toInt() &&
                pRect.height() in 60..(screenH * 0.22f).toInt()
            ) {
                bestBounds.set(pRect)
            }
            val nextParent = currentParent.parent
            currentParent.recycle()
            currentParent = nextParent
            depth++
        }

        // Fallback if only the centered "Accept in 3s" text bounds were exposed
        if (bestBounds.width() < (screenW * 0.45f).toInt() && bestBounds.height() > 0) {
            bestBounds.left = (screenW * 0.08f).toInt()
            bestBounds.right = (screenW * 0.92f).toInt()
        }

        return Pair(textNode, bestBounds)
    }

    private fun extractPorterRideData(
        root: AccessibilityNodeInfo,
        cropRect: android.graphics.Rect?
    ): PorterRideData {
        val rawTexts = mutableListOf<String>()
        collectTextList(root, rawTexts, cropRect)
        val texts = rawTexts.map { it.trim() }.filter { it.isNotEmpty() }.distinct()

        // 1. Extract Fare (e.g. ₹46)
        var fare = -1f
        val currencyRegex = Regex("(?:₹|rs\\.?)\\s*([0-9]+\\.?[0-9]*)|([0-9]+\\.?[0-9]*)\\s*(?:₹|rs\\.?)", RegexOption.IGNORE_CASE)
        for (t in texts) {
            val m = currencyRegex.find(t) ?: continue
            val valStr = m.groupValues[1].ifEmpty { m.groupValues[2] }
            val parsed = valStr.toFloatOrNull()
            if (parsed != null && parsed > fare) {
                fare = parsed
            }
        }

        val distRegex = Regex("([0-9.]+)\\s*(km|m)\\b", RegexOption.IGNORE_CASE)
        val distParenRegex = Regex("\\(\\s*[0-9.]+\\s*(?:km|m)\\s*\\)", RegexOption.IGNORE_CASE)

        fun parseSection(lines: List<String>): Pair<String, Float> {
            var km = -1f
            val addrParts = mutableListOf<String>()
            for (line in lines) {
                if (currencyRegex.containsMatchIn(line) && line.length <= 12) continue
                if (km < 0f) {
                    val dm = distRegex.find(line)
                    if (dm != null) {
                        val v = dm.groupValues[1].toFloatOrNull()
                        if (v != null) {
                            km = if (dm.groupValues[2].equals("m", ignoreCase = true)) v / 1000f else v
                        }
                    }
                }
                val cleaned = line.replace(distParenRegex, "").trim().trimEnd(',')
                if (cleaned.length >= 2 &&
                    !cleaned.equals("pickup", ignoreCase = true) &&
                    !cleaned.equals("drop", ignoreCase = true)
                ) {
                    addrParts.add(cleaned)
                }
            }
            return Pair(addrParts.joinToString(", "), km)
        }

        val pickupIdx = texts.indexOfFirst { it.equals("pickup", ignoreCase = true) || it.equals("pick up", ignoreCase = true) }
        val dropIdx = texts.indexOfFirst { it.equals("drop", ignoreCase = true) }

        var pickupText = ""
        var dropText = ""
        var pickupKm = -1f
        var dropKm = -1f

        if (pickupIdx >= 0 && dropIdx > pickupIdx) {
            val pickupSection = parseSection(texts.subList(pickupIdx + 1, dropIdx))
            pickupText = pickupSection.first
            pickupKm = pickupSection.second

            val dropSection = parseSection(texts.subList(dropIdx + 1, texts.size))
            dropText = dropSection.first
            dropKm = dropSection.second
        } else {
            // Fallback: find lines containing "(X km)" / "(X m)" in order
            val parenDistLines = texts.withIndex().filter { (_, t) -> distParenRegex.containsMatchIn(t) }
            if (parenDistLines.isNotEmpty()) {
                val pStart = parenDistLines[0].index
                val pEnd = if (parenDistLines.size > 1) parenDistLines[1].index else texts.size
                val pSec = parseSection(texts.subList(pStart, pEnd))
                pickupText = pSec.first
                pickupKm = pSec.second
            }
            if (parenDistLines.size > 1) {
                val dStart = parenDistLines[1].index
                val dSec = parseSection(texts.subList(dStart, texts.size))
                dropText = dSec.first
                dropKm = dSec.second
            }
        }

        return PorterRideData(
            pickupText = pickupText,
            dropText = dropText,
            pickupKm = pickupKm,
            dropKm = dropKm,
            fare = fare
        )
    }

    private fun performPorterSwipe(bounds: android.graphics.Rect): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return false

        val startX = bounds.left.toFloat() + (bounds.width() * 0.08f)
        val endX = bounds.right.toFloat() - (bounds.width() * 0.06f)
        val centerY = bounds.exactCenterY()

        if (endX <= startX + 20f) return false

        val path = android.graphics.Path().apply {
            moveTo(startX, centerY)
            lineTo(endX, centerY)
        }

        val gestureBuilder = android.accessibilityservice.GestureDescription.Builder()
        // Smooth fast 200ms Left-to-Right swipe so it completes well before 3s/2s/1s expiry
        gestureBuilder.addStroke(
            android.accessibilityservice.GestureDescription.StrokeDescription(path, 0L, 200L)
        )

        val callback = object : GestureResultCallback() {
            override fun onCompleted(gestureDescription: android.accessibilityservice.GestureDescription?) {
                Log.d(TAG, "[PORTER] Left-to-Right swipe completed ($startX -> $endX, y=$centerY)")
            }
            override fun onCancelled(gestureDescription: android.accessibilityservice.GestureDescription?) {
                Log.w(TAG, "[PORTER] Left-to-Right swipe cancelled ($startX -> $endX, y=$centerY)")
            }
        }

        val dispatched = dispatchGesture(gestureBuilder.build(), callback, null)
        Log.d(TAG, "[PORTER] dispatchGesture Left-to-Right swipe ($startX -> $endX, y=$centerY) => $dispatched")
        return dispatched
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Namma Yatri (in.juspay.nammayatripartner) Isolated Helpers
    // ─────────────────────────────────────────────────────────────────────────

    private data class NammaYatriRideData(
        val pickupText: String,
        val dropText: String,
        val pickupKm: Float,
        val dropKm: Float,
        val fare: Float
    )

    private data class NammaYatriNodeText(
        val text: String,
        val bounds: android.graphics.Rect
    )

    private data class NammaYatriDistAnchor(
        val km: Float,
        val centerY: Int,
        val rawText: String
    )

    private fun dumpNammaYatriNodesLimited(root: AccessibilityNodeInfo, maxNodes: Int = 40) {
        val rect = android.graphics.Rect()
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        val toRecycle = mutableListOf<AccessibilityNodeInfo>()
        queue.add(root)
        var dumped = 0

        try {
            while (queue.isNotEmpty() && dumped < maxNodes) {
                val node = queue.removeFirst()
                if (node != root) toRecycle.add(node)

                for (i in 0 until node.childCount) {
                    node.getChild(i)?.let { queue.add(it) }
                }

                if (!node.isVisibleToUser) continue
                val t = node.text?.toString()?.trim()?.replace("\n", " ")?.take(100).orEmpty()
                val d = node.contentDescription?.toString()?.trim()?.replace("\n", " ")?.take(100).orEmpty()
                if (t.isEmpty() && d.isEmpty() && !node.isClickable) continue

                node.getBoundsInScreen(rect)
                val cls = node.className?.toString()?.substringAfterLast('.') ?: ""
                Log.d(
                    NAMMA_YATRI_DEBUG_TAG,
                    "NODE[$dumped]: text='$t' desc='$d' cls=$cls click=${node.isClickable} vis=${node.isVisibleToUser} bounds=$rect"
                )
                dumped++
            }
        } finally {
            while (queue.isNotEmpty()) {
                val rem = queue.removeFirst()
                if (rem != root) {
                    try { rem.recycle() } catch (_: Exception) {}
                }
            }
            for (n in toRecycle) {
                try { n.recycle() } catch (_: Exception) {}
            }
        }
    }

    private fun isNammaYatriAcceptText(candidate: String, keywords: List<String>): Boolean {
        val normalized = candidate.trim().replace(WHITESPACE_REGEX, " ").lowercase(Locale.ROOT)
        if (normalized.isEmpty()) return false
        val excluded = listOf("acceptance", "accept terms", "auto-accept", "auto accept", "accepted")
        if (excluded.any { normalized.contains(it) }) return false

        return keywords.any { kw ->
            val lowerKw = kw.lowercase(Locale.ROOT)
            if (normalized == lowerKw) {
                true
            } else if (lowerKw.all { it.code < 128 }) {
                Regex("\\b${Regex.escape(lowerKw)}\\b", RegexOption.IGNORE_CASE).containsMatchIn(normalized)
            } else {
                normalized.contains(lowerKw, ignoreCase = true)
            }
        }
    }

    private fun resolveVisibleClickableNammaYatriNode(node: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        var current: AccessibilityNodeInfo? = node
        while (current != null) {
            if (current.isClickable && current.isEnabled && current.isVisibleToUser) {
                return current
            }
            current = current.parent
        }
        return if (node.isVisibleToUser && node.isEnabled) node else null
    }

    private fun findNammaYatriAcceptButton(
        root: AccessibilityNodeInfo,
        keywords: List<String>
    ): AccessibilityNodeInfo? {
        val screenH = resources.displayMetrics.heightPixels
        val minTopY = (screenH * 0.25f).toInt()
        val rect = android.graphics.Rect()

        // 1. Iterative BFS scanning BOTH node.text and node.contentDescription independently
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)
        while (queue.isNotEmpty()) {
            val node = queue.removeFirst()
            for (i in 0 until node.childCount) {
                node.getChild(i)?.let { queue.add(it) }
            }
            if (!node.isVisibleToUser) continue

            val rawText = node.text?.toString().orEmpty()
            val rawDesc = node.contentDescription?.toString().orEmpty()
            val matched = isNammaYatriAcceptText(rawText, keywords) || isNammaYatriAcceptText(rawDesc, keywords)
            if (!matched) continue

            node.getBoundsInScreen(rect)
            if (rect.isEmpty || rect.top < minTopY) continue

            val resolved = resolveVisibleClickableNammaYatriNode(node)
            if (resolved != null) return resolved
        }

        // 2. Native findAccessibilityNodeInfosByText fallback
        for (kw in keywords) {
            val nodes = try { root.findAccessibilityNodeInfosByText(kw) } catch (_: Exception) { emptyList() }
            for (node in nodes) {
                if (!node.isVisibleToUser) {
                    node.recycle()
                    continue
                }
                val rawText = node.text?.toString().orEmpty()
                val rawDesc = node.contentDescription?.toString().orEmpty()
                if (isNammaYatriAcceptText(rawText, keywords) || isNammaYatriAcceptText(rawDesc, keywords)) {
                    node.getBoundsInScreen(rect)
                    if (!rect.isEmpty && rect.top >= minTopY) {
                        val resolved = resolveVisibleClickableNammaYatriNode(node)
                        if (resolved != null) return resolved
                    }
                }
                node.recycle()
            }
        }
        return null
    }

    private fun extractNammaYatriRideData(
        root: AccessibilityNodeInfo,
        cropRect: android.graphics.Rect?
    ): NammaYatriRideData {
        val rawNodes = mutableListOf<NammaYatriNodeText>()
        val seenKeys = HashSet<String>()

        fun collect(node: AccessibilityNodeInfo) {
            if (!node.isVisibleToUser) return
            val b = android.graphics.Rect()
            node.getBoundsInScreen(b)
            if (!b.isEmpty && b.width() > 0 && b.height() > 0) {
                if (cropRect == null || b.centerY() < cropRect.bottom) {
                    val t = node.text?.toString()?.trim().orEmpty().ifEmpty {
                        if (node.childCount == 0) node.contentDescription?.toString()?.trim().orEmpty() else ""
                    }
                    if (t.isNotEmpty()) {
                        val dedupKey = "${b.top / 6}|$t"
                        if (seenKeys.add(dedupKey)) {
                            rawNodes.add(NammaYatriNodeText(t, b))
                        }
                    }
                }
            }
            for (i in 0 until node.childCount) {
                val child = node.getChild(i) ?: continue
                try { collect(child) } finally { child.recycle() }
            }
        }

        collect(root)
        val sortedNodes = rawNodes.sortedWith(compareBy({ it.bounds.top }, { it.bounds.left }))

        val rateRegex = Regex(
            """(?:₹|rs\.?|inr)?\s*[0-9]+(?:,[0-9]{2,3})*(?:\.[0-9]+)?\s*/\s*(?:km|ಕಿ\.?\s*ಮೀ\.?|ಕಿಮೀ)""",
            RegexOption.IGNORE_CASE
        )
        val standaloneRateRegex = Regex(
            """^\s*(?:₹|rs\.?|inr)?\s*[0-9]+(?:,[0-9]{2,3})*(?:\.[0-9]+)?\s*/\s*(?:km|ಕಿ\.?\s*ಮೀ\.?|ಕಿಮೀ)\s*$""",
            RegexOption.IGNORE_CASE
        )
        val currencyPrefixOnlyRegex = Regex(
            """^\s*(?:₹|rs\.?|inr)\s*$""",
            RegexOption.IGNORE_CASE
        )
        val pureNumberRegex = Regex(
            """^\s*([0-9]+(?:,[0-9]{2,3})*(?:\.[0-9]+)?)\s*$"""
        )
        val currencyRegex = Regex(
            """(?:₹|rs\.?|inr)\s*([0-9]+(?:,[0-9]{2,3})*(?:\.[0-9]+)?)|([0-9]+(?:,[0-9]{2,3})*(?:\.[0-9]+)?)\s*(?:₹|rs\.?|inr)""",
            RegexOption.IGNORE_CASE
        )
        val distRegex = Regex(
            """(\d+(?:\.\d+)?)\s*(km|ಕಿ\.?\s*ಮೀ\.?|ಕಿಮೀ|m|ಮೀ)(?![a-zA-Z\u0C80-\u0CFF])""",
            RegexOption.IGNORE_CASE
        )
        val durationOnlyRegex = Regex(
            """^\s*(?:\d+\s*(?:hr|hrs|h|min|mins|sec|s|ನಿಮಿಷ|ಗಂಟೆ)\s*[•·|\-\s]*)+$""",
            RegexOption.IGNORE_CASE
        )
        val uiNoiseExact = setOf(
            "x", "×", "✕", "•", "-", "accept", "decline", "reject", "skip",
            "pickup", "pick up", "drop", "destination",
            "cash", "upi", "online", "inr", "swipe", "close", "dismiss", "cancel",
            "ಸ್ವೀಕರಿಸಿ", "ಸ್ವೀಕರಿಸು", "ಒಪ್ಪಿಕೊಳ್ಳಿ"
        )

        var fare = -1f
        val ignoredRates = mutableListOf<String>()
        val distAnchors = mutableListOf<NammaYatriDistAnchor>()
        val addressCandidates = mutableListOf<NammaYatriNodeText>()
        val consumed = BooleanArray(sortedNodes.size)

        for (i in sortedNodes.indices) {
            if (consumed[i]) continue
            val item = sortedNodes[i]
            val raw = item.text

            // 0. Pair standalone currency node ('₹'/'Rs'/'INR') with closest right-hand same-row node
            if (currencyPrefixOnlyRegex.matches(raw)) {
                var bestIdx = -1
                var bestDx = Int.MAX_VALUE
                for (j in sortedNodes.indices) {
                    if (j == i || consumed[j]) continue
                    val other = sortedNodes[j]
                    val sameRow = kotlin.math.abs(other.bounds.centerY() - item.bounds.centerY()) <= 35 ||
                        kotlin.math.abs(other.bounds.top - item.bounds.top) <= 35
                    if (sameRow && other.bounds.left >= item.bounds.left - 10) {
                        val dx = other.bounds.left - item.bounds.left
                        if (dx < bestDx) {
                            bestDx = dx
                            bestIdx = j
                        }
                    }
                }
                if (bestIdx != -1) {
                    val paired = sortedNodes[bestIdx]
                    val pairedText = paired.text
                    if (standaloneRateRegex.matches(pairedText) || rateRegex.containsMatchIn(pairedText)) {
                        ignoredRates.add("${raw.trim()}${pairedText.trim()}")
                        consumed[i] = true
                        consumed[bestIdx] = true
                        Log.d(
                            NAMMA_YATRI_DEBUG_TAG,
                            "RAW_NODE (y=${item.bounds.top}): '$raw' + '${pairedText}' -> SKIPPED_RATE"
                        )
                        continue
                    }
                    val numMatch = pureNumberRegex.find(pairedText)
                    if (numMatch != null) {
                        val parsed = numMatch.groupValues[1].replace(",", "").toFloatOrNull()
                        if (parsed != null && parsed > fare) {
                            fare = parsed
                        }
                        consumed[i] = true
                        consumed[bestIdx] = true
                        Log.d(
                            NAMMA_YATRI_DEBUG_TAG,
                            "RAW_NODE (y=${item.bounds.top}): '$raw' + '$pairedText' -> COMBINED_FARE($fare)"
                        )
                        continue
                    }
                }
                consumed[i] = true
                Log.d(NAMMA_YATRI_DEBUG_TAG, "RAW_NODE (y=${item.bounds.top}): '$raw' -> SKIPPED_FARE")
                continue
            }

            // 0b. Skip standalone per-km rate nodes like '27/km' or '₹27/km'
            if (standaloneRateRegex.matches(raw)) {
                ignoredRates.add(raw.trim())
                consumed[i] = true
                Log.d(NAMMA_YATRI_DEBUG_TAG, "RAW_NODE (y=${item.bounds.top}): '$raw' -> SKIPPED_RATE")
                continue
            }

            val rateMatches = rateRegex.findAll(raw).map { it.value.trim() }.toList()
            if (rateMatches.isNotEmpty()) {
                ignoredRates.addAll(rateMatches)
            }
            val cleanedForFare = raw.replace(rateRegex, " ").trim()

            // 1. Parse single-node fare ONLY after stripping /km tokens
            val fareMatch = currencyRegex.find(cleanedForFare)
            if (fareMatch != null) {
                val valStr = fareMatch.groupValues[1].ifEmpty { fareMatch.groupValues[2] }.replace(",", "")
                val parsed = valStr.toFloatOrNull()
                if (parsed != null && parsed > fare) {
                    fare = parsed
                }
            }

            // Skip currency/rate/duration/close noise from distance & address checks
            val hasRateOnly = rateMatches.isNotEmpty() && cleanedForFare.isEmpty()
            val hasCurrency = fareMatch != null || cleanedForFare.contains("₹")
            val isDurationOnly = durationOnlyRegex.matches(raw)

            // 2. Detect distance anchors (EN + KN, m -> / 1000f)
            val distMatch = if (!hasCurrency && !hasRateOnly) distRegex.find(raw) else null
            val looksLikeDistLine = distMatch != null && (
                (raw.length <= 36 && !raw.contains(",")) ||
                    raw.contains("•") || raw.contains("·") ||
                    raw.contains("min", ignoreCase = true) ||
                    raw.contains("ನಿಮಿಷ") ||
                    raw.contains("hr", ignoreCase = true) ||
                    raw.contains("ಗಂಟೆ")
            )
            if (looksLikeDistLine) {
                val v = distMatch.groupValues[1].toFloatOrNull()
                if (v != null) {
                    val unit = distMatch.groupValues[2].lowercase(Locale.ROOT)
                    val km = if (unit == "m" || unit == "ಮೀ") v / 1000f else v
                    distAnchors.add(NammaYatriDistAnchor(km, item.bounds.centerY(), raw))
                    consumed[i] = true
                    Log.d(NAMMA_YATRI_DEBUG_TAG, "RAW_NODE (y=${item.bounds.top}): '$raw' -> DIST_ANCHOR(${km}km)")
                    continue
                }
            }

            // 3. Filter remaining noise & keep address nodes
            val normalized = normalizeVehicleCategoryText(raw)
            val strippedNonRate = cleanedForFare.replace(currencyRegex, "").trim()
            val isNoise = raw.length < 3 ||
                hasRateOnly ||
                (hasCurrency && strippedNonRate.length < 3) ||
                isDurationOnly ||
                raw.matches(Regex("^[0-9.,\\s]+$")) ||
                normalized in uiNoiseExact ||
                normalized in NAMMA_YATRI_SKIPPED_VEHICLE_KEYWORDS

            consumed[i] = true
            if (isNoise) {
                val reason = when {
                    hasRateOnly -> "SKIPPED_RATE"
                    hasCurrency -> "SKIPPED_FARE"
                    normalized in NAMMA_YATRI_SKIPPED_VEHICLE_KEYWORDS -> "SKIPPED_VEHICLE"
                    else -> "SKIPPED_NOISE"
                }
                Log.d(NAMMA_YATRI_DEBUG_TAG, "RAW_NODE (y=${item.bounds.top}): '$raw' -> $reason")
            } else {
                addressCandidates.add(item)
                Log.d(NAMMA_YATRI_DEBUG_TAG, "RAW_NODE (y=${item.bounds.top}): '$raw' -> KEPT_ADDR_CANDIDATE")
            }
        }

        val pickupKm = distAnchors.getOrNull(0)?.km ?: -1f
        val dropKm = distAnchors.getOrNull(1)?.km ?: -1f

        fun joinAddressParts(parts: List<NammaYatriNodeText>): String {
            if (parts.isEmpty()) return ""
            val sb = StringBuilder()
            for (p in parts) {
                val seg = p.text.trim()
                if (seg.isEmpty()) continue
                if (sb.isEmpty()) {
                    sb.append(seg)
                } else if (sb.endsWith(",") || sb.endsWith(", ")) {
                    if (!sb.endsWith(" ")) sb.append(" ")
                    sb.append(seg)
                } else {
                    sb.append(", ").append(seg)
                }
            }
            return sb.toString().replace(Regex(",\\s*,"), ",").trim().trimEnd(',')
        }

        var pickupText = ""
        var dropText = ""

        if (distAnchors.size >= 2) {
            val pickupDistY = distAnchors[0].centerY
            val dropDistY = distAnchors[1].centerY
            val pickupBand = addressCandidates.filter { it.bounds.centerY() >= pickupDistY - 10 && it.bounds.centerY() < dropDistY - 4 }
            val dropBand = addressCandidates.filter { it.bounds.centerY() >= dropDistY - 10 }
            pickupText = joinAddressParts(pickupBand)
            dropText = joinAddressParts(dropBand)
        }

        // Top-to-bottom fallback if both distance anchors were not present or left empty
        if (pickupText.isEmpty() && dropText.isEmpty() && addressCandidates.isNotEmpty()) {
            pickupText = addressCandidates[0].text
            if (addressCandidates.size > 1) {
                dropText = addressCandidates[1].text
            }
        } else if (pickupText.isEmpty() && addressCandidates.isNotEmpty()) {
            pickupText = addressCandidates.firstOrNull { it.text != dropText }?.text ?: ""
        } else if (dropText.isEmpty() && addressCandidates.size > 1) {
            dropText = addressCandidates.lastOrNull { it.text != pickupText }?.text ?: ""
        }

        Log.d(
            NAMMA_YATRI_DEBUG_TAG,
            "PARSED: fare=$fare ignoredRates=$ignoredRates pickupKm=$pickupKm dropKm=$dropKm pickup='$pickupText' drop='$dropText'"
        )

        return NammaYatriRideData(
            pickupText = pickupText,
            dropText = dropText,
            pickupKm = pickupKm,
            dropKm = dropKm,
            fare = fare
        )
    }

    private fun performGestureSwipe(bounds: android.graphics.Rect) {

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {

            val startX = bounds.left.toFloat() + (bounds.width() * 0.1f)

            val centerY = bounds.exactCenterY()

            val endX = bounds.right.toFloat() - (bounds.width() * 0.1f)

            executeAdbSwipe(startX, centerY, endX, centerY)

            val path = android.graphics.Path()

            path.moveTo(startX, centerY)

            path.lineTo(endX, centerY)

            

            val gestureBuilder = android.accessibilityservice.GestureDescription.Builder()

            gestureBuilder.addStroke(android.accessibilityservice.GestureDescription.StrokeDescription(path, 0, 400))

            dispatchGesture(gestureBuilder.build(), null, null)

        }

    }



    



    private fun findClickableWithKeyword(node: AccessibilityNodeInfo, keyword: String, cropRect: android.graphics.Rect?): AccessibilityNodeInfo? {

        if (!isNodeInCropRect(node, cropRect)) return null

        val text = node.text?.toString()?.trim() ?: node.contentDescription?.toString()?.trim() ?: ""

        if (text.contains(keyword, ignoreCase = true)) {

            var current: AccessibilityNodeInfo? = node

            while (current != null) {

                if (current.isClickable && current.isEnabled) return current

                current = current.parent

            }

        }

        for (i in 0 until node.childCount) {

            val child = node.getChild(i) ?: continue

            val result = findClickableWithKeyword(child, keyword, cropRect)

            if (result != null) return result

        }

        return null

    }



    // ─────────────────────────────────────────────────────────────────────────

    // Crop Box Setup UI

    // ─────────────────────────────────────────────────────────────────────────



    fun showCropBoxSetup(appName: String) {

        Handler(Looper.getMainLooper()).post {

            val appConfig = APP_CONFIGS.find { it.displayName == appName } ?: return@post

            val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager

            

            val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

            val savedLeft = prefs.getFloat("${appConfig.packageName}_crop_left", -1f)

            val savedTop = prefs.getFloat("${appConfig.packageName}_crop_top", -1f)

            val savedRight = prefs.getFloat("${appConfig.packageName}_crop_right", -1f)

            val savedBottom = prefs.getFloat("${appConfig.packageName}_crop_bottom", -1f)



            val layout = android.widget.FrameLayout(this)

            val cropView = CropBoxView(this)

            if (savedLeft != -1f) {

                cropView.setInitialRect(android.graphics.RectF(savedLeft, savedTop, savedRight, savedBottom))

            }



            val saveBtn = android.widget.Button(this).apply {

                text = "SAVE ZONE FOR ${appConfig.displayName.uppercase()}"

                setBackgroundColor(android.graphics.Color.parseColor("#FF00C853"))

                setTextColor(android.graphics.Color.WHITE)

                textSize = 16f

                setPadding(40, 20, 40, 20)

                setOnClickListener {

                    val r = cropView.cropRect

                    prefs.edit()

                        .putFloat("${appConfig.packageName}_crop_left", r.left)

                        .putFloat("${appConfig.packageName}_crop_top", r.top)

                        .putFloat("${appConfig.packageName}_crop_right", r.right)

                        .putFloat("${appConfig.packageName}_crop_bottom", r.bottom)

                        .apply()

                    wm.removeView(layout)

                    cropBoxOverlayLayout = null

                    updateNotification("✅ Target Zone saved for ${appConfig.displayName}")

                    onRideDetected?.invoke(appConfig.displayName, "Crop Box Saved Successfully!")

                }

            }



            val cancelBtn = android.widget.Button(this).apply {

                text = "CANCEL"

                setBackgroundColor(android.graphics.Color.parseColor("#FFD32F2F"))

                setTextColor(android.graphics.Color.WHITE)

                textSize = 16f

                setPadding(40, 20, 40, 20)

                setOnClickListener {

                    wm.removeView(layout)

                    cropBoxOverlayLayout = null

                }

            }



            val btnContainer = android.widget.LinearLayout(this).apply {

                orientation = android.widget.LinearLayout.HORIZONTAL

                gravity = Gravity.CENTER

                addView(cancelBtn, android.widget.LinearLayout.LayoutParams(

                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT,

                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT

                ).apply { setMargins(0, 0, 20, 0) })

                addView(saveBtn)

            }



            layout.addView(cropView)

            layout.addView(btnContainer, android.widget.FrameLayout.LayoutParams(

                android.widget.FrameLayout.LayoutParams.WRAP_CONTENT,

                android.widget.FrameLayout.LayoutParams.WRAP_CONTENT

            ).apply {

                gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL

                bottomMargin = 100

            })



            val params = WindowManager.LayoutParams(

                WindowManager.LayoutParams.MATCH_PARENT,

                WindowManager.LayoutParams.MATCH_PARENT,

                WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,

                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or

                        WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,

                android.graphics.PixelFormat.TRANSLUCENT

            )



            try {

                cropBoxOverlayLayout?.let { wm.removeView(it) } // remove old if exists

                wm.addView(layout, params)

                cropBoxOverlayLayout = layout

                updateNotification("Open ${appConfig.displayName} app to set Crop Box")

            } catch (e: Exception) {

                Log.e(TAG, "CropBox error: ${e.message}")

            }

        }

    }



    // ─────────────────────────────────────────────────────────────────────────

    // Vibration

    // ─────────────────────────────────────────────────────────────────────────



    private fun vibrateDevice() {

        try {

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {

                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager

                vm.defaultVibrator.vibrate(VibrationEffect.createOneShot(400, VibrationEffect.DEFAULT_AMPLITUDE))

            } else {

                @Suppress("DEPRECATION")

                val v = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {

                    v.vibrate(VibrationEffect.createOneShot(400, VibrationEffect.DEFAULT_AMPLITUDE))

                } else { @Suppress("DEPRECATION") v.vibrate(400) }

            }

        } catch (e: Exception) { Log.e(TAG, "Vibrate: ${e.message}") }

    }



    // ─────────────────────────────────────────────────────────────────────────

    // Visual Click Effect

    // ─────────────────────────────────────────────────────────────────────────



    private fun showClickEffect(rect: android.graphics.Rect) {

        Handler(Looper.getMainLooper()).post {

            try {

                val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager

                val clickView = android.view.View(this).apply {

                    background = android.graphics.drawable.GradientDrawable().apply {

                        shape = android.graphics.drawable.GradientDrawable.RECTANGLE

                        cornerRadius = 20f

                        setColor(Color.parseColor("#66FF9800")) // Semi-transparent amber

                        setStroke(8, Color.parseColor("#FFFF9800"))

                    }

                }

                

                val params = WindowManager.LayoutParams(

                    rect.width(),

                    rect.height(),

                    WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,

                    WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or

                            WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or

                            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or

                            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,

                    android.graphics.PixelFormat.TRANSLUCENT

                ).apply {

                    gravity = Gravity.TOP or Gravity.START

                    x = rect.left

                    y = rect.top

                }



                wm.addView(clickView, params)



                clickView.animate()

                    .alpha(0f)

                    .scaleX(1.2f)

                    .scaleY(1.2f)

                    .setDuration(600)

                    .withEndAction {

                        try {

                            wm.removeView(clickView)

                        } catch (e: Exception) {}

                    }

                    .start()

            } catch (e: Exception) {

                Log.e(TAG, "Click effect error: \${e.message}")

            }

        }

    }



    // ─────────────────────────────────────────────────────────────────────────

    // Notification

    // ─────────────────────────────────────────────────────────────────────────



    private fun createNotificationChannel() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val ch = NotificationChannel(
                    CHANNEL_ID, "Sikkithu", NotificationManager.IMPORTANCE_LOW
                ).apply { setShowBadge(false) }
                (getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager)
                    ?.createNotificationChannel(ch)
            }
        } catch (t: Throwable) {
            Log.w(TAG, "createNotificationChannel notice: ${t.message}")
        }
    }



    private fun buildNotification(text: String): Notification {

        val pi = PendingIntent.getActivity(

            this, 0, Intent(this, MainActivity::class.java),

            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

        )



        // Banking Mode Action in Notification

        val bankingIntent = Intent(this, BankingModeReceiver::class.java).apply {

            action = BankingModeReceiver.ACTION_DISABLE_BANKING

        }

        val bankingPendingIntent = PendingIntent.getBroadcast(

            this, 101, bankingIntent,

            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

        )



        return NotificationCompat.Builder(this, CHANNEL_ID)

            .setContentTitle("🚖 Sikkithu Active")

            .setContentText(text)

            .setSmallIcon(android.R.drawable.ic_menu_mylocation)

            .setContentIntent(pi).setOngoing(true)

            .setPriority(NotificationCompat.PRIORITY_LOW)

            .addAction(

                android.R.drawable.ic_lock_power_off,

                "🏦 Banking Mode (Turn Off)",

                bankingPendingIntent

            )

            .build()

    }



    fun disableForBanking(context: Context) {

        try {

            Handler(Looper.getMainLooper()).post {

                Toast.makeText(

                    context,

                    "🏦 Banking Mode ಆನ್ ಮಾಡಲಾಗಿದೆ. Accessibility ತಾತ್ಕಾಲಿಕವಾಗಿ ನಿಲ್ಲಿಸಲಾಗಿದೆ.",

                    Toast.LENGTH_LONG

                ).show()

            }

            // Hide HUD

            setHUDVisibility(false)

            // Cancel notification

            (getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager)?.cancel(NOTIFICATION_ID)

            // Stop accessibility service via Android API

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {

                disableSelf()

            }

            Log.d(TAG, "Banking mode enabled: Accessibility service disabled via disableSelf()")

        } catch (e: Exception) {

            Log.e(TAG, "Error disabling for banking: ${e.message}")

        }

    }



    fun updateNotification(text: String) {
        try {
            (getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager)
                ?.notify(NOTIFICATION_ID, buildNotification(text))
        } catch (t: Throwable) {
            Log.w(TAG, "Notification post failed: ${t.message}")
        }
    }

}





