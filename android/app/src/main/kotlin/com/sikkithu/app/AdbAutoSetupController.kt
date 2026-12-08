package com.sikkithu.app

import android.accessibilityservice.GestureDescription
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import android.view.Gravity
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

enum class AdbAutoSetupStep {
    IDLE,
    WAITING_FOR_WIRELESS_DEBUGGING_PAGE,
    OPENING_PAIRING_POPUP,
    READING_PAIRING_AND_CONNECTING
}

class AdbAutoSetupController(private val service: CoreHelperService) {

    companion object {
        private const val TAG = "AdbAutoSetup"
        private const val WAIT_WIRELESS_PAGE_TIMEOUT_MS = 90000L
        private const val PAIRING_STEP_TIMEOUT_MS = 20000L
        private const val MAIN_PORT_WAIT_MS = 1400L
        private const val POPUP_SETTLE_DELAY_MS = 550L

        fun isWifiConnected(context: Context): Boolean {
            return try {
                val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    val net = cm.activeNetwork ?: return false
                    val caps = cm.getNetworkCapabilities(net) ?: return false
                    caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
                } else {
                    @Suppress("DEPRECATION")
                    val info = cm.activeNetworkInfo
                    @Suppress("DEPRECATION")
                    info != null && info.isConnected && info.type == ConnectivityManager.TYPE_WIFI
                }
            } catch (_: Exception) {
                false
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var currentStep: AdbAutoSetupStep = AdbAutoSetupStep.IDLE
    private var stepStartedAt: Long = 0L

    private var isPairingInFlight = false
    private var capturedConnectPort: Int = -1
    private var capturedWifiIp: String = ""
    private var wirelessPageFirstSeenAt: Long = 0L
    private var popupOpenedAt: Long = 0L
    private var lastActionAt = 0L

    // Floating control overlay (Status + STOP button)
    private var wm: WindowManager? = null
    private var overlayLayout: LinearLayout? = null
    private var statusTextView: TextView? = null
    private var isOverlayAttached = false

    val isActive: Boolean
        get() = currentStep != AdbAutoSetupStep.IDLE

    private val timeoutRunnable = object : Runnable {
        override fun run() {
            if (!isActive) return
            val elapsed = System.currentTimeMillis() - stepStartedAt
            val limit = if (currentStep == AdbAutoSetupStep.WAITING_FOR_WIRELESS_DEBUGGING_PAGE) {
                WAIT_WIRELESS_PAGE_TIMEOUT_MS
            } else {
                PAIRING_STEP_TIMEOUT_MS
            }

            if (elapsed > limit) {
                val diag = "MainPort=${if (capturedConnectPort > 0) capturedConnectPort else "N/A"} | IP=${capturedWifiIp.ifEmpty { "?" }}"
                val msg = when (currentStep) {
                    AdbAutoSetupStep.WAITING_FOR_WIRELESS_DEBUGGING_PAGE ->
                        "Timed out waiting for Wireless debugging screen (90s).\nDebug: $diag"
                    AdbAutoSetupStep.READING_PAIRING_AND_CONNECTING ->
                        "Pairing timed out.\nDebug: $diag"
                    else ->
                        "Could not read 6-digit pairing code or port from popup.\nDebug: $diag"
                }
                finishWithFailure(msg)
                return
            }

            handler.postDelayed(this, 600L)
        }
    }

    fun start(): Boolean {
        if (isActive) {
            Log.w(TAG, "Auto-Setup already active at step: $currentStep")
            return true
        }
        if (!isWifiConnected(service)) {
            emitUpdate(isRunning = false, success = false, message = "Wi-Fi is OFF. Connect to Wi-Fi/Hotspot first.")
            return false
        }
        if (AdbManager.isConnected) {
            emitUpdate(isRunning = false, success = true, message = "Wi-Fi ADB is already connected!")
            return true
        }

        isPairingInFlight = false
        capturedConnectPort = -1
        capturedWifiIp = ""
        wirelessPageFirstSeenAt = 0L
        popupOpenedAt = 0L
        lastActionAt = 0L

        showFloatingOverlay()
        handler.post(timeoutRunnable)

        transitionTo(
            AdbAutoSetupStep.WAITING_FOR_WIRELESS_DEBUGGING_PAGE,
            "📱 Wireless debugging ಪರದೆಗೆ ಹೋಗಿ..."
        )

        // Open Developer Options directly if enabled (saves taps), else open Settings
        if (AdbManager.isDeveloperOptionsEnabled(service)) {
            launchDeveloperOptions()
        } else {
            launchMainSettings()
        }
        return true
    }

    fun stopByUser() {
        Log.d(TAG, "Auto-Setup stopped by user at step $currentStep")
        cleanup()
        emitUpdate(isRunning = false, success = false, message = "AI Auto-Setup stopped by user.")
        bringSikkithuToFront()
    }

    fun destroy() {
        cleanup()
    }

    private fun transitionTo(next: AdbAutoSetupStep, statusMessage: String) {
        Log.d(TAG, "Step: $currentStep -> $next ($statusMessage)")
        currentStep = next
        stepStartedAt = System.currentTimeMillis()
        updateOverlayStatus(statusMessage)
        emitUpdate(isRunning = true, success = false, message = statusMessage)
    }

    fun onAccessibilityEvent(event: AccessibilityEvent) {
        if (!isActive) return
        val pkg = event.packageName?.toString() ?: return

        // Ignore our own overlay / app events while waiting for Settings
        if (pkg == service.packageName) return

        evaluateCurrentWindows()
    }

    private fun evaluateCurrentWindows() {
        if (!isActive) return
        val roots = collectVisibleRoots()
        if (roots.isEmpty()) return

        try {
            when (currentStep) {
                AdbAutoSetupStep.WAITING_FOR_WIRELESS_DEBUGGING_PAGE -> handleWaitingForWirelessPage(roots)
                AdbAutoSetupStep.OPENING_PAIRING_POPUP,
                AdbAutoSetupStep.READING_PAIRING_AND_CONNECTING -> handlePairingPopup(roots)
                AdbAutoSetupStep.IDLE -> {}
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Error in state $currentStep: ${t.message}", t)
        } finally {
            roots.forEach { try { it.recycle() } catch (_: Exception) {} }
        }
    }

    // ── Simplified Step Handlers ─────────────────────────────────────────────

    private fun handleWaitingForWirelessPage(roots: List<AccessibilityNodeInfo>) {
        // If user already opened the "Pair with device" popup directly, wait settle & handle it
        val existingPopup = findPairingPopupRoot(roots)
        if (existingPopup != null) {
            if (popupOpenedAt == 0L) popupOpenedAt = System.currentTimeMillis()
            handlePairingPopup(roots)
            return
        }

        val pairButton = findNodeByKeywords(roots, listOf("pair device with pairing code", "pairing code"))
            ?: return

        val now = System.currentTimeMillis()
        if (wirelessPageFirstSeenAt == 0L) {
            wirelessPageFirstSeenAt = now
        }

        // Capture Main Connect Port (e.g., 192.168.1.5:41235) BEFORE tapping pairing button
        val allTexts = collectAllStrings(roots)
        val ipPortRegex = Regex("""\b(\d{1,3}(?:\.\d{1,3}){3}):(\d{4,5})\b""")
        for (t in allTexts) {
            val m = ipPortRegex.find(t)
            if (m != null) {
                val ip = m.groupValues[1]
                val port = m.groupValues[2].toIntOrNull()
                if (port != null && port > 0) {
                    capturedWifiIp = ip
                    capturedConnectPort = port
                    Log.d(TAG, "Captured Main Connect Port from Wireless debugging screen: $capturedWifiIp:$capturedConnectPort")
                    break
                }
            }
        }

        // Wait up to 1.4s on Redmi/HyperOS for IP:Port to finish populating before clicking Pair button
        if (capturedConnectPort <= 0 && (now - wirelessPageFirstSeenAt) < MAIN_PORT_WAIT_MS) {
            updateOverlayStatus("🤖 Reading Main Port...")
            handler.postDelayed({
                if (isActive && currentStep == AdbAutoSetupStep.WAITING_FOR_WIRELESS_DEBUGGING_PAGE) {
                    evaluateCurrentWindows()
                }
            }, 350L)
            return
        }

        if (now - lastActionAt > 500L) {
            lastActionAt = now
            popupOpenedAt = now
            transitionTo(
                AdbAutoSetupStep.OPENING_PAIRING_POPUP,
                "🤖 Tapping 'Pair device with pairing code'..."
            )
            clickClickableOrSelf(pairButton)
            // Schedule post-settle scan so Samsung/Android 16 dialog finishes rendering
            handler.postDelayed({
                if (isActive && currentStep == AdbAutoSetupStep.OPENING_PAIRING_POPUP) {
                    evaluateCurrentWindows()
                }
            }, POPUP_SETTLE_DELAY_MS + 50L)
        }
    }

    private fun handlePairingPopup(roots: List<AccessibilityNodeInfo>) {
        if (isPairingInFlight) return

        val now = System.currentTimeMillis()
        val elapsedSincePopup = now - popupOpenedAt
        if (popupOpenedAt > 0L && elapsedSincePopup < POPUP_SETTLE_DELAY_MS) {
            handler.postDelayed({
                if (isActive && !isPairingInFlight) {
                    evaluateCurrentWindows()
                }
            }, POPUP_SETTLE_DELAY_MS - elapsedSincePopup + 40L)
            return
        }

        // Isolate ONLY the foreground pairing popup window so background Main Port never mixes with Pairing Port!
        val popupRoot = findPairingPopupRoot(roots) ?: return
        val popupTexts = collectAllStrings(listOf(popupRoot))

        val ipPortRegex = Regex("""\b(\d{1,3}(?:\.\d{1,3}){3}):(\d{4,5})\b""")
        val codeRegex = Regex("""\b(\d{6})\b""")

        var pairingIp = ""
        var pairingPort = -1
        var pairingCode = ""

        for (t in popupTexts) {
            val pm = ipPortRegex.find(t)
            if (pm != null) {
                val candidateIp = pm.groupValues[1]
                val candidatePort = pm.groupValues[2].toIntOrNull() ?: -1
                // Never accidentally pick the background Main Connect Port if both appeared in same tree
                if (candidatePort > 0 && (pairingPort <= 0 || pairingPort == capturedConnectPort)) {
                    if (candidatePort != capturedConnectPort || pairingPort <= 0) {
                        pairingIp = candidateIp
                        pairingPort = candidatePort
                    }
                }
            }
            if (pairingCode.isEmpty()) {
                val withoutIpPort = ipPortRegex.replace(t, " ")
                val cm = codeRegex.find(withoutIpPort)
                if (cm != null) {
                    pairingCode = cm.groupValues[1]
                }
            }
        }

        if (pairingPort > 0 && pairingPort == capturedConnectPort) {
            // If we only saw MainPort so far (popup still animating), wait briefly for PairingPort
            Log.w(TAG, "Only MainPort ($pairingPort) seen in popup; waiting for PairingPort...")
            return
        }

        if (pairingPort > 0 && pairingCode.length == 6) {
            isPairingInFlight = true
            val resolvedHostIp = pairingIp.ifEmpty { capturedWifiIp }
            val connectPort = if (capturedConnectPort > 0 && capturedConnectPort != pairingPort) {
                capturedConnectPort
            } else {
                -1
            }

            val diag = "MainPort=${if (connectPort > 0) connectPort else "N/A"} | Pair=${resolvedHostIp.ifEmpty { "?" }}:$pairingPort | CodeLen=${pairingCode.length}"
            Log.d(TAG, "Pairing popup read -> $diag")
            transitionTo(
                AdbAutoSetupStep.READING_PAIRING_AND_CONNECTING,
                "🔗 Pairing Wi-Fi ADB ($pairingPort)..."
            )

            AdbManager.pairAndConnect(
                context = service,
                pairingPort = pairingPort,
                pairingCode = pairingCode,
                connPort = if (connectPort > 0) connectPort else pairingPort,
                targetHostIp = resolvedHostIp
            ) { success, msg ->
                handler.post {
                    if (!isActive && !isPairingInFlight) return@post
                    if (success && AdbManager.isConnected) {
                        Log.d(TAG, "AI Auto-Setup ADB connected successfully! $msg | $diag")
                        cleanup()
                        emitUpdate(isRunning = false, success = true, message = "$msg\n$diag")
                        bringSikkithuToFront()
                    } else if (success) {
                        // Pairing succeeded (e.g. Redmi didn't expose Main Port in advance)
                        Log.d(TAG, "AI Auto-Setup Paired only (needs Main Port): $msg | $diag")
                        cleanup()
                        emitUpdate(
                            isRunning = false,
                            success = true,
                            isPairedOnly = true,
                            message = "$msg\n$diag"
                        )
                        bringSikkithuToFront()
                    } else {
                        finishWithFailure("$msg\nDebug: $diag")
                    }
                }
            }
        }
    }

    /**
     * Picks ONLY the foreground "Pair with device" popup root so background
     * Wireless Debugging window strings (Main Port) don't pollute Pairing Port extraction.
     */
    private fun findPairingPopupRoot(roots: List<AccessibilityNodeInfo>): AccessibilityNodeInfo? {
        // 1. Check active window first
        val active = try { service.rootInActiveWindow } catch (_: Exception) { null }
        if (active != null) {
            val activeTexts = collectAllStrings(listOf(active))
            val isPopup = isPairingPopupTexts(activeTexts)
            if (isPopup) {
                // Keep active if it matches; note: recycle active only if NOT returned
                // Actually check if active already matches a root in `roots` to avoid leak
                val matchingExisting = roots.lastOrNull { isPairingPopupTexts(collectAllStrings(listOf(it))) }
                try { active.recycle() } catch (_: Exception) {}
                if (matchingExisting != null) return matchingExisting
            } else {
                try { active.recycle() } catch (_: Exception) {}
            }
        }

        // 2. Otherwise inspect windows in reverse (topmost window first)
        return roots.lastOrNull { root ->
            isPairingPopupTexts(collectAllStrings(listOf(root)))
        }
    }

    private fun isPairingPopupTexts(texts: List<String>): Boolean {
        val hasLabel = texts.any {
            it.contains("wi-fi pairing code", ignoreCase = true) ||
                it.contains("pair with device", ignoreCase = true) ||
                it.contains("pairing code", ignoreCase = true)
        }
        if (!hasLabel) return false
        val ipPortRegex = Regex("""\b\d{1,3}(?:\.\d{1,3}){3}:(\d{4,5})\b""")
        val codeRegex = Regex("""\b\d{6}\b""")
        return texts.any { ipPortRegex.containsMatchIn(it) } &&
            texts.any { codeRegex.containsMatchIn(ipPortRegex.replace(it, " ")) }
    }

    // ── Intents & Navigation ─────────────────────────────────────────────────

    private fun launchMainSettings() {
        try {
            val intent = Intent(Settings.ACTION_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            service.startActivity(intent)
        } catch (e: Exception) {
            Log.w(TAG, "Could not launch Settings: ${e.message}")
        }
    }

    private fun launchDeveloperOptions() {
        try {
            val intent = Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            service.startActivity(intent)
        } catch (e: Exception) {
            Log.w(TAG, "Could not launch Developer Options: ${e.message}")
            launchMainSettings()
        }
    }

    private fun bringSikkithuToFront() {
        try {
            val intent = Intent(service, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
            }
            service.startActivity(intent)
        } catch (e: Exception) {
            Log.e(TAG, "Failed returning to Sikkithu: ${e.message}")
        }
    }

    // ── Accessibility Tree Utilities ─────────────────────────────────────────

    private fun collectVisibleRoots(): List<AccessibilityNodeInfo> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            service.windows
                ?.mapNotNull { try { it.root } catch (_: Exception) { null } }
                ?.ifEmpty { listOfNotNull(service.rootInActiveWindow) }
                ?: listOfNotNull(service.rootInActiveWindow)
        } else {
            listOfNotNull(service.rootInActiveWindow)
        }
    }

    private fun collectAllStrings(roots: List<AccessibilityNodeInfo>): List<String> {
        val out = mutableListOf<String>()
        fun walk(node: AccessibilityNodeInfo) {
            val t = node.text?.toString()?.trim()
            if (!t.isNullOrEmpty()) out.add(t)
            val d = node.contentDescription?.toString()?.trim()
            if (!d.isNullOrEmpty() && d != t) out.add(d)
            for (i in 0 until node.childCount) {
                val c = node.getChild(i) ?: continue
                walk(c)
            }
        }
        roots.forEach { walk(it) }
        return out
    }

    private fun findNodeByKeywords(roots: List<AccessibilityNodeInfo>, keywords: List<String>): AccessibilityNodeInfo? {
        for (kw in keywords) {
            for (root in roots) {
                val found = walkFind(root) { node ->
                    val t = node.text?.toString()?.trim() ?: node.contentDescription?.toString()?.trim() ?: ""
                    node.isVisibleToUser && t.contains(kw, ignoreCase = true)
                }
                if (found != null) return found
            }
        }
        return null
    }

    private fun clickClickableOrSelf(node: AccessibilityNodeInfo): Boolean {
        var curr: AccessibilityNodeInfo? = node
        var depth = 0
        while (curr != null && depth < 5) {
            if (curr.isClickable && curr.isEnabled) {
                if (curr.performAction(AccessibilityNodeInfo.ACTION_CLICK)) return true
            }
            curr = curr.parent
            depth++
        }
        val rect = Rect()
        node.getBoundsInScreen(rect)
        if (!rect.isEmpty && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            val path = Path().apply {
                moveTo(rect.exactCenterX(), rect.exactCenterY())
                lineTo(rect.exactCenterX() + 1f, rect.exactCenterY() + 1f)
            }
            val builder = GestureDescription.Builder()
            builder.addStroke(GestureDescription.StrokeDescription(path, 0L, 25L))
            return service.dispatchGesture(builder.build(), null, null)
        }
        return false
    }

    private fun walkFind(
        node: AccessibilityNodeInfo,
        predicate: (AccessibilityNodeInfo) -> Boolean
    ): AccessibilityNodeInfo? {
        if (predicate(node)) return node
        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            val res = walkFind(child, predicate)
            if (res != null) return res
        }
        return null
    }

    // ── Completion & Floating STOP Overlay ───────────────────────────────────

    private fun finishWithFailure(reason: String) {
        Log.w(TAG, "AI Auto-Setup failed: $reason")
        cleanup()
        emitUpdate(isRunning = false, success = false, message = reason)
        bringSikkithuToFront()
    }

    private fun cleanup() {
        currentStep = AdbAutoSetupStep.IDLE
        isPairingInFlight = false
        handler.removeCallbacksAndMessages(null)
        removeFloatingOverlay()
    }

    private fun emitUpdate(
        isRunning: Boolean,
        success: Boolean,
        message: String,
        isPairedOnly: Boolean = false
    ) {
        CoreHelperService.onAdbAutoSetupUpdate?.invoke(
            mapOf(
                "isRunning" to isRunning,
                "success" to success,
                "isPairedOnly" to isPairedOnly,
                "message" to message,
                "step" to currentStep.name
            )
        )
    }

    private fun showFloatingOverlay() {
        handler.post {
            try {
                if (isOverlayAttached) return@post
                wm = service.getSystemService(Context.WINDOW_SERVICE) as WindowManager

                val container = LinearLayout(service).apply {
                    orientation = LinearLayout.HORIZONTAL
                    gravity = Gravity.CENTER_VERTICAL
                    setPadding(20, 14, 16, 14)
                    background = GradientDrawable().apply {
                        shape = GradientDrawable.RECTANGLE
                        cornerRadius = 32f
                        setColor(Color.parseColor("#EE0B1426"))
                        setStroke(3, Color.parseColor("#FF00E5FF"))
                    }
                }

                val tv = TextView(service).apply {
                    text = "📱 Wireless debugging ಪರದೆಗೆ ಹೋಗಿ..."
                    setTextColor(Color.WHITE)
                    textSize = 12.5f
                    typeface = Typeface.DEFAULT_BOLD
                    maxLines = 2
                    layoutParams = LinearLayout.LayoutParams(
                        0,
                        LinearLayout.LayoutParams.WRAP_CONTENT,
                        1f
                    ).apply { setMargins(0, 0, 14, 0) }
                }

                val stopBtn = Button(service).apply {
                    text = "STOP"
                    setTextColor(Color.WHITE)
                    textSize = 11.5f
                    typeface = Typeface.DEFAULT_BOLD
                    setPadding(24, 10, 24, 10)
                    minHeight = 0
                    minimumHeight = 0
                    minWidth = 0
                    minimumWidth = 0
                    background = GradientDrawable().apply {
                        shape = GradientDrawable.RECTANGLE
                        cornerRadius = 20f
                        setColor(Color.parseColor("#FFEF4444"))
                    }
                    setOnClickListener { stopByUser() }
                }

                container.addView(tv)
                container.addView(stopBtn)

                val screenW = service.resources.displayMetrics.widthPixels
                val params = WindowManager.LayoutParams(
                    (screenW * 0.90f).toInt(),
                    WindowManager.LayoutParams.WRAP_CONTENT,
                    WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                    WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                        WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                    PixelFormat.TRANSLUCENT
                ).apply {
                    gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
                    y = 110
                }

                wm?.addView(container, params)
                overlayLayout = container
                statusTextView = tv
                isOverlayAttached = true
            } catch (t: Throwable) {
                Log.e(TAG, "Failed attaching floating STOP overlay: ${t.message}")
            }
        }
    }

    private fun updateOverlayStatus(text: String) {
        handler.post {
            try {
                statusTextView?.text = text
            } catch (_: Exception) {}
        }
    }

    private fun removeFloatingOverlay() {
        handler.post {
            try {
                if (isOverlayAttached) {
                    overlayLayout?.let { wm?.removeView(it) }
                }
            } catch (_: Exception) {
            } finally {
                overlayLayout = null
                statusTextView = null
                isOverlayAttached = false
            }
        }
    }
}
