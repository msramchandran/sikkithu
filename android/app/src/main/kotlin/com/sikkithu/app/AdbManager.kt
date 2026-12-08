package com.sikkithu.app

import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.util.Log
import io.github.muntashirakon.adb.AbsAdbConnectionManager
import io.github.muntashirakon.adb.AdbStream
import kotlinx.coroutines.*
import org.bouncycastle.asn1.x500.X500Name
import org.bouncycastle.cert.jcajce.JcaX509CertificateConverter
import org.bouncycastle.cert.jcajce.JcaX509v3CertificateBuilder
import org.bouncycastle.operator.jcajce.JcaContentSignerBuilder
import org.conscrypt.Conscrypt
import java.io.*
import java.math.BigInteger
import java.security.*
import java.security.cert.Certificate
import java.security.cert.CertificateFactory
import java.security.spec.PKCS8EncodedKeySpec
import java.util.Date
import java.util.concurrent.TimeUnit

object AdbManager {
    private const val TAG = "AdbManager"
    private const val PREFS_NAME = "SikkithuPrefs"

    private var isRawAdbConnected: Boolean = false

    val isConnected: Boolean
        get() {
            if (!isRawAdbConnected) return false
            val mgr = managerInstance
            if (mgr != null && !mgr.isConnected) {
                isRawAdbConnected = false
                return false
            }
            // If running on persistent localhost tcpip:5555, Wi-Fi may be intentionally OFF
            if (connectPort == 5555) {
                return true
            }
            val ctx = appContext
            if (ctx != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val wifiAdb = try {
                    Settings.Global.getInt(ctx.contentResolver, "adb_wifi_enabled", -1)
                } catch (_: Exception) {
                    -1
                }
                if (wifiAdb == 0 && (mgr == null || !mgr.isConnected)) {
                    isRawAdbConnected = false
                    return false
                }
            }
            return true
        }

    val isTcpip5555: Boolean
        get() = isConnected && connectPort == 5555

    var connectPort: Int = -1
        private set

    private var appContext: Context? = null
    private var managerInstance: MyAdbConnectionManager? = null
    private var activeHostIp: String = "127.0.0.1"
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())

    class MyAdbConnectionManager(
        private val context: Context,
        hostIp: String = "127.0.0.1"
    ) : AbsAdbConnectionManager() {
        private val mPrivateKey: PrivateKey
        private val mCertificate: Certificate

        init {
            setHostAddress(hostIp)
            setApi(Build.VERSION.SDK_INT)
            setTimeout(5000, TimeUnit.MILLISECONDS)

            val keys = loadOrGenerateKeys(context)
            mPrivateKey = keys.first
            mCertificate = keys.second
        }

        override fun getPrivateKey(): PrivateKey = mPrivateKey
        override fun getCertificate(): Certificate = mCertificate
        override fun getDeviceName(): String = "Sikkithu"
    }

    fun init(context: Context) {
        try {
            appContext = context.applicationContext
            try {
                Security.insertProviderAt(Conscrypt.newProvider(), 1)
            } catch (t: Throwable) {
                Log.w(TAG, "Conscrypt init notice: ${t.message}")
            }

            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            isRawAdbConnected = prefs.getBoolean("adb_is_connected", false)
            connectPort = prefs.getInt("adb_connect_port", -1)

            scope.launch {
                // 1. Try saved port (especially 5555 localhost)
                if (isRawAdbConnected && connectPort > 0) {
                    try {
                        val mgr = getOrConnectManager(context, connectPort)
                        if (mgr.isConnected) return@launch
                    } catch (t: Throwable) {
                        Log.w(TAG, "Background ADB reconnect notice: ${t.message}")
                    }
                }
                // 2. Probe 127.0.0.1:5555 in case tcpip:5555 daemon is already active
                try {
                    val probeMgr = MyAdbConnectionManager(context, "127.0.0.1")
                    if (probeMgr.connect("127.0.0.1", 5555)) {
                        managerInstance = probeMgr
                        activeHostIp = "127.0.0.1"
                        connectPort = 5555
                        isRawAdbConnected = true
                        prefs.edit()
                            .putBoolean("adb_is_connected", true)
                            .putInt("adb_connect_port", 5555)
                            .apply()
                        Log.d(TAG, "Reconnected automatically to persistent 127.0.0.1:5555")
                    } else {
                        try { probeMgr.disconnect() } catch (_: Exception) {}
                    }
                } catch (_: Throwable) {
                    // 5555 not active; ignore silently
                }
            }
        } catch (t: Throwable) {
            Log.w(TAG, "AdbManager init notice: ${t.message}")
        }
    }

    private fun getOrConnectManager(context: Context, port: Int): MyAdbConnectionManager {
        var mgr = managerInstance
        if (mgr == null) {
            mgr = MyAdbConnectionManager(context, activeHostIp)
            managerInstance = mgr
        }
        if (!mgr.isConnected) {
            Log.d(TAG, "Connecting to $activeHostIp:$port...")
            mgr.connect(activeHostIp, port)
        }
        return mgr
    }

    private fun loadOrGenerateKeys(context: Context): Pair<PrivateKey, Certificate> {
        val keyFile = File(context.filesDir, "adb_private.key")
        val certFile = File(context.filesDir, "adb_cert.crt")

        if (keyFile.exists() && certFile.exists()) {
            try {
                val kf = KeyFactory.getInstance("RSA")
                val keyBytes = keyFile.readBytes()
                val privateKey = kf.generatePrivate(PKCS8EncodedKeySpec(keyBytes))

                val cf = CertificateFactory.getInstance("X.509")
                val cert = certFile.inputStream().use { cf.generateCertificate(it) }
                return Pair(privateKey, cert)
            } catch (e: Exception) {
                Log.w(TAG, "Failed to load existing keys, generating new: ${e.message}")
            }
        }

        val kpg = KeyPairGenerator.getInstance("RSA")
        kpg.initialize(2048)
        val kp = kpg.generateKeyPair()

        val notBefore = Date(System.currentTimeMillis() - 24 * 60 * 60 * 1000L)
        val notAfter = Date(System.currentTimeMillis() + 30L * 365 * 24 * 60 * 60 * 1000L)
        val serial = BigInteger.valueOf(System.currentTimeMillis())
        val name = X500Name("CN=Sikkithu")

        val certBuilder = JcaX509v3CertificateBuilder(
            name,
            serial,
            notBefore,
            notAfter,
            name,
            kp.public
        )

        val signer = JcaContentSignerBuilder("SHA256withRSA").build(kp.private)
        val certHolder = certBuilder.build(signer)
        val cert = JcaX509CertificateConverter().getCertificate(certHolder)

        try {
            keyFile.writeBytes(kp.private.encoded)
            certFile.writeBytes(cert.encoded)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to save ADB key pair: ${e.message}")
        }

        return Pair(kp.private, cert)
    }

    fun pairAndConnect(
        context: Context,
        pairingPort: Int,
        pairingCode: String,
        connPort: Int,
        targetHostIp: String? = null,
        callback: (Boolean, String) -> Unit
    ) {
        scope.launch {
            val hostsToTry = listOfNotNull(
                "127.0.0.1",
                targetHostIp?.trim()?.takeIf { it.isNotEmpty() && it != "127.0.0.1" }
            )
            try {
                try {
                    managerInstance?.disconnect()
                } catch (_: Exception) {}
                managerInstance = null

                var mgr: MyAdbConnectionManager? = null
                var paired = false
                var pairedHost = "127.0.0.1"
                var lastPairError = ""

                // Step 1: Real SPAKE2 Pairing over TLS (tries 127.0.0.1 first, then extracted Wi-Fi IP)
                for (host in hostsToTry) {
                    try {
                        Log.d(TAG, "Starting ADB Pairing on $host:$pairingPort with code: $pairingCode...")
                        val attemptMgr = MyAdbConnectionManager(context, host)
                        val ok = attemptMgr.pair(host, pairingPort, pairingCode.trim())
                        if (ok) {
                            mgr = attemptMgr
                            managerInstance = attemptMgr
                            paired = true
                            pairedHost = host
                            activeHostIp = host
                            break
                        } else {
                            lastPairError = "pair() returned false on $host:$pairingPort"
                            try { attemptMgr.disconnect() } catch (_: Exception) {}
                        }
                    } catch (e: Exception) {
                        lastPairError = "${e.javaClass.simpleName}: ${e.localizedMessage ?: e.message ?: "error"} on $host:$pairingPort"
                        Log.w(TAG, "Pairing attempt failed on $host:$pairingPort -> $lastPairError")
                    }
                }

                if (!paired || mgr == null) {
                    val reason = if (lastPairError.isNotEmpty()) lastPairError else "Check 6-digit code & port"
                    withContext(Dispatchers.Main) {
                        callback(false, "Pairing failed [$reason]")
                    }
                    return@launch
                }

                Log.d(TAG, "Pairing successful on $pairedHost:$pairingPort!")

                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                prefs.edit()
                    .putBoolean("adb_is_paired", true)
                    .putInt("adb_pairing_port", pairingPort)
                    .putString("adb_pairing_code", pairingCode)
                    .apply()

                // Step 2: Connect to adbd via TLS if a distinct connectPort was provided
                var connected = false
                var lastConnectError = ""
                if (connPort > 0 && connPort != pairingPort) {
                    val connectHosts = listOf(pairedHost) + hostsToTry.filter { it != pairedHost }
                    for (host in connectHosts) {
                        try {
                            Log.d(TAG, "Connecting to $host:$connPort...")
                            mgr.setHostAddress(host)
                            if (mgr.connect(host, connPort)) {
                                connected = true
                                activeHostIp = host
                                break
                            }
                        } catch (e: Exception) {
                            lastConnectError = "${e.javaClass.simpleName}: ${e.localizedMessage ?: e.message}"
                            Log.w(TAG, "Direct connect to $host:$connPort failed: $lastConnectError")
                        }
                    }
                }

                // If user entered same port or direct connect failed, try auto-discovery via mDNS
                if (!connected) {
                    Log.d(TAG, "Trying auto-discovery via connectTls...")
                    try {
                        connected = mgr.connectTls(context, 3500)
                    } catch (e: Exception) {
                        lastConnectError = "${e.javaClass.simpleName}: ${e.localizedMessage ?: e.message}"
                    }
                }

                if (connected || mgr.isConnected) {
                    val initialPort = if (connPort > 0 && connPort != pairingPort) connPort else 5555
                    prefs.edit()
                        .putBoolean("adb_is_connected", true)
                        .putInt("adb_connect_port", initialPort)
                        .apply()

                    isRawAdbConnected = true
                    connectPort = initialPort

                    val switchedTo5555 = finalizeSetupAfterConnect(context, mgr, initialPort, prefs)
                    val modeMsg = if (switchedTo5555) {
                        "✅ Connected (Offline Ready • Port 5555)"
                    } else {
                        "✅ Connected (Wi-Fi Only • Port $connectPort)"
                    }

                    withContext(Dispatchers.Main) {
                        callback(true, modeMsg)
                    }
                } else {
                    // Pairing succeeded! But Main Connect Port was not captured/reachable yet
                    val extra = if (lastConnectError.isNotEmpty()) " ($lastConnectError)" else ""
                    withContext(Dispatchers.Main) {
                        callback(true, "✅ Device Paired! Please enter Main Port from Wireless Debugging and tap Connect Only.$extra")
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Pairing error: ${e.message}", e)
                withContext(Dispatchers.Main) {
                    val msg = "${e.javaClass.simpleName}: ${e.localizedMessage ?: e.message ?: "Pairing failed"}"
                    callback(false, "Error: $msg")
                }
            }
        }
    }

    fun connectOnly(
        context: Context,
        connPort: Int,
        callback: (Boolean, String) -> Unit
    ) {
        scope.launch {
            try {
                Log.d(TAG, "Connecting to ADB on port: $connPort...")
                try {
                    managerInstance?.disconnect()
                } catch (_: Exception) {}
                managerInstance = null

                val mgr = MyAdbConnectionManager(context)
                managerInstance = mgr

                var connected = false
                if (connPort > 0) {
                    try {
                        connected = mgr.connect("127.0.0.1", connPort)
                    } catch (e: Exception) {
                        Log.w(TAG, "Direct connect to $connPort failed: ${e.message}")
                    }
                }

                if (!connected) {
                    Log.d(TAG, "Direct connect failed, attempting mDNS connectTls...")
                    try {
                        connected = mgr.connectTls(context, 3000)
                    } catch (e: Exception) {
                        Log.w(TAG, "connectTls mDNS notice: ${e.message}")
                    }
                }

                if (connected || mgr.isConnected) {
                    val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit()
                        .putBoolean("adb_is_connected", true)
                        .putInt("adb_connect_port", connPort)
                        .apply()

                    isRawAdbConnected = true
                    connectPort = connPort

                    val switchedTo5555 = finalizeSetupAfterConnect(context, mgr, connPort, prefs)
                    val modeMsg = if (switchedTo5555) {
                        "✅ Connected (Offline Ready • Port 5555)"
                    } else {
                        "✅ Connected (Wi-Fi Only • Port $connectPort)"
                    }

                    withContext(Dispatchers.Main) {
                        callback(true, modeMsg)
                    }
                } else {
                    withContext(Dispatchers.Main) {
                        callback(false, "Could not connect to port $connPort. Make sure Wireless Debugging is ON.")
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Connect error: ${e.message}", e)
                withContext(Dispatchers.Main) {
                    val msg = e.localizedMessage ?: e.message ?: "Connection failed"
                    callback(false, "Error: $msg")
                }
            }
        }
    }

    private suspend fun finalizeSetupAfterConnect(
        context: Context,
        mgr: MyAdbConnectionManager,
        originalPort: Int,
        prefs: android.content.SharedPreferences
    ): Boolean {
        // 1. Grant WRITE_SECURE_SETTINGS & disable ADB authorization timeout (persists across Wi-Fi OFF & reboots)
        try {
            val grantStream = mgr.openStream("shell:pm grant ${context.packageName} android.permission.WRITE_SECURE_SETTINGS\n")
            try { grantStream.openInputStream().use { it.readBytes() } } catch (_: Exception) {}
            try { grantStream.close() } catch (_: Exception) {}
            Log.d(TAG, "Granted WRITE_SECURE_SETTINGS via ADB")
        } catch (e: Exception) {
            Log.w(TAG, "pm grant WRITE_SECURE_SETTINGS notice: ${e.message}")
        }
        try {
            val authStream = mgr.openStream("shell:settings put global adb_allowed_connection_time 0\n")
            try { authStream.openInputStream().use { it.readBytes() } } catch (_: Exception) {}
            try { authStream.close() } catch (_: Exception) {}
            Log.d(TAG, "Disabled ADB authorization timeout (adb_allowed_connection_time = 0)")
        } catch (e: Exception) {
            Log.w(TAG, "adb_allowed_connection_time notice: ${e.message}")
        }

        // 2. Switch adbd to TCP/IP 5555 for offline/Mobile Data persistence
        var switchedTo5555 = (originalPort == 5555)
        if (!switchedTo5555) {
            val savedHost = activeHostIp
            try {
                Log.d(TAG, "Switching adbd to tcpip:5555...")
                val tcpStream = mgr.openStream("tcpip:5555")
                try { tcpStream.openInputStream().use { it.readBytes() } } catch (_: Exception) {}
                try { tcpStream.close() } catch (_: Exception) {}
                try { mgr.disconnect() } catch (_: Exception) {}
                managerInstance = null

                delay(1300)

                var tcpMgr: MyAdbConnectionManager? = null
                for (attempt in 1..3) {
                    try {
                        val candidate = MyAdbConnectionManager(context, "127.0.0.1")
                        if (candidate.connect("127.0.0.1", 5555)) {
                            tcpMgr = candidate
                            break
                        } else {
                            try { candidate.disconnect() } catch (_: Exception) {}
                        }
                    } catch (e: Exception) {
                        Log.w(TAG, "127.0.0.1:5555 attempt $attempt failed: ${e.message}")
                    }
                    delay(500)
                }

                if (tcpMgr != null && tcpMgr.isConnected) {
                    managerInstance = tcpMgr
                    activeHostIp = "127.0.0.1"
                    connectPort = 5555
                    isRawAdbConnected = true
                    prefs.edit()
                        .putBoolean("adb_is_connected", true)
                        .putInt("adb_connect_port", 5555)
                        .apply()
                    switchedTo5555 = true
                    Log.d(TAG, "✅ Switched successfully to 127.0.0.1:5555!")
                } else {
                    // Fallback: restore original Wi-Fi ADB connection
                    Log.w(TAG, "tcpip:5555 unreachable, falling back to $savedHost:$originalPort")
                    val fallbackMgr = MyAdbConnectionManager(context, savedHost)
                    if (fallbackMgr.connect(savedHost, originalPort)) {
                        managerInstance = fallbackMgr
                        activeHostIp = savedHost
                        connectPort = originalPort
                        isRawAdbConnected = true
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "tcpip:5555 switch error: ${e.message}")
            }
        }

        // 3. Final step: Auto-enable Developer Option Bypass AFTER tcpip:5555 completes (verified via read-back)
        if (isDebugBuild(context)) {
            Log.d(TAG, "Debug build detected — skipping silent auto Developer Option bypass after ADB connect")
        } else {
            try {
                val bypassResult = executeDeveloperOptionsHideStage1And2(context, hideDevOptions = true)
                Log.d(
                    TAG,
                    "Auto-bypass after ADB setup: success=${bypassResult.success}, reason=${bypassResult.reasonCode}, wifiFallback=${bypassResult.usedWifiFallback}"
                )
            } catch (e: Exception) {
                prefs.edit().putBoolean("ola_dev_bypass_enabled", false).apply()
                Log.w(TAG, "Auto dev bypass notice: ${e.message}")
            }
        }

        return switchedTo5555
    }

    fun isDebugBuild(context: Context): Boolean {
        return (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
    }

    fun isWriteSecureSettingsGranted(context: Context): Boolean {
        return context.checkCallingOrSelfPermission(android.Manifest.permission.WRITE_SECURE_SETTINGS) ==
                PackageManager.PERMISSION_GRANTED
    }

    fun isDeveloperOptionsEnabled(context: Context): Boolean {
        return try {
            Settings.Global.getInt(
                context.contentResolver,
                Settings.Global.DEVELOPMENT_SETTINGS_ENABLED,
                0
            ) == 1
        } catch (e: Exception) {
            false
        }
    }

    data class DevBypassResult(
        val success: Boolean,
        val message: String,
        val reasonCode: String = "NONE",
        val manufacturer: String = "",
        val shellError: String = "",
        val isDevOptionsActive: Boolean = false,
        val usedWifiFallback: Boolean = false,
        val adbAlive: Boolean = false
    )

    private fun isXiaomiOrRedmiDevice(): Boolean {
        return listOf(Build.MANUFACTURER, Build.BRAND, Build.MODEL).any { value ->
            val lower = value?.lowercase().orEmpty()
            lower.contains("xiaomi") || lower.contains("redmi") || lower.contains("poco")
        }
    }

    private fun getDeviceManufacturerLabel(): String {
        return listOf(Build.MANUFACTURER, Build.BRAND)
            .filter { !it.isNullOrBlank() }
            .distinct()
            .joinToString(" ")
    }

    private fun hasSecurityRestrictionError(output: String): Boolean {
        return output.contains("SecurityException", ignoreCase = true) ||
            output.contains("Permission denial", ignoreCase = true) ||
            output.contains("Neither user", ignoreCase = true) ||
            output.contains("requires android.permission", ignoreCase = true)
    }

    private suspend fun executeDeveloperOptionsHideStage1And2(
        context: Context,
        hideDevOptions: Boolean
    ): DevBypassResult {
        val targetValue = if (hideDevOptions) 0 else 1
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val manufacturer = getDeviceManufacturerLabel()
        val isXiaomiBrand = isXiaomiOrRedmiDevice()
        val restrictionCode = if (isXiaomiBrand) "XIAOMI_SECURITY_RESTRICTION" else "OEM_RESTRICTION"

        var stage1ShellOutput = ""
        var stage1HadSecurityError = false
        var attemptedStage1 = false

        // Stage 1: Exact existing method — always runs first
        if (isWriteSecureSettingsGranted(context)) {
            attemptedStage1 = true
            try {
                Settings.Global.putInt(
                    context.contentResolver,
                    Settings.Global.DEVELOPMENT_SETTINGS_ENABLED,
                    targetValue
                )
                Log.d(TAG, "Stage 1: development_settings_enabled putInt($targetValue) invoked")
            } catch (se: SecurityException) {
                stage1HadSecurityError = true
                stage1ShellOutput = se.message ?: "SecurityException"
                Log.w(TAG, "Stage 1 direct putInt SecurityException: $stage1ShellOutput")
            } catch (e: Exception) {
                stage1ShellOutput = e.message ?: "Exception"
                if (hasSecurityRestrictionError(stage1ShellOutput)) {
                    stage1HadSecurityError = true
                }
                Log.w(TAG, "Stage 1 direct putInt failed: $stage1ShellOutput")
            }
        } else if (isConnected) {
            attemptedStage1 = true
            val (_, grantOut) = executeShellWithOutput(
                "pm grant ${context.packageName} android.permission.WRITE_SECURE_SETTINGS"
            )
            val (_, putOut) = executeShellWithOutput(
                "settings put global development_settings_enabled $targetValue"
            )
            stage1ShellOutput = listOf(grantOut, putOut)
                .filter { it.isNotBlank() }
                .joinToString(" | ")
            if (hasSecurityRestrictionError(stage1ShellOutput)) {
                stage1HadSecurityError = true
            }
        } else {
            if (hideDevOptions) {
                prefs.edit().putBoolean("ola_dev_bypass_enabled", false).apply()
            }
            return DevBypassResult(
                success = false,
                message = "Could not update settings. Please connect WiFi ADB first.",
                reasonCode = "ADB_NOT_CONNECTED",
                manufacturer = manufacturer,
                isDevOptionsActive = isDeveloperOptionsEnabled(context),
                adbAlive = false
            )
        }

        if (attemptedStage1) {
            delay(250L)
        }

        val devActiveAfterStage1 = isDeveloperOptionsEnabled(context)
        val actualStage1 = if (devActiveAfterStage1) 1 else 0
        if (actualStage1 == targetValue) {
            prefs.edit().putBoolean("ola_dev_bypass_enabled", hideDevOptions).apply()
            val okMsg = if (hideDevOptions) {
                "Developer Options hidden (Ola bypass active)"
            } else {
                "Developer Options restored"
            }
            return DevBypassResult(
                success = true,
                message = okMsg,
                reasonCode = "NONE",
                manufacturer = manufacturer,
                isDevOptionsActive = devActiveAfterStage1,
                usedWifiFallback = false,
                adbAlive = isConnected
            )
        }

        // If user tried to RESTORE (targetValue == 1) and Stage 1 failed
        if (!hideDevOptions) {
            prefs.edit().putBoolean("ola_dev_bypass_enabled", false).apply()
            return DevBypassResult(
                success = false,
                message = "Could not restore Developer Options due to OS restriction.",
                reasonCode = restrictionCode,
                manufacturer = manufacturer,
                shellError = stage1ShellOutput.take(240),
                isDevOptionsActive = devActiveAfterStage1,
                usedWifiFallback = false,
                adbAlive = isConnected
            )
        }

        // Stage 2A: Security restriction detected — do NOT run Stage 2B
        if (stage1HadSecurityError) {
            prefs.edit().putBoolean("ola_dev_bypass_enabled", false).apply()
            return DevBypassResult(
                success = false,
                message = if (isXiaomiBrand) {
                    "Blocked by MIUI/HyperOS security. Enable 'USB debugging (Security settings)' in Developer Options."
                } else {
                    "Blocked by OS security policy ($manufacturer)."
                },
                reasonCode = restrictionCode,
                manufacturer = manufacturer,
                shellError = stage1ShellOutput.take(240),
                isDevOptionsActive = devActiveAfterStage1,
                usedWifiFallback = false,
                adbAlive = isConnected
            )
        }

        // Stage 2B: Auto-reset fallback ONLY when no SecurityException, read-back still 1, and tcpip:5555 is active
        if (isConnected && isTcpip5555) {
            Log.d(TAG, "Stage 2B: Stage 1 read-back stayed 1 without SecurityException; trying adb_wifi_enabled 0 fallback on tcpip:5555")
            val (_, wifiOut) = executeShellWithOutput("settings put global adb_wifi_enabled 0")
            val (_, devOut) = executeShellWithOutput("settings put global development_settings_enabled 0")
            delay(250L)

            val devActiveAfterStage2 = isDeveloperOptionsEnabled(context)
            val (aliveOk, aliveOut) = executeShellWithOutput("echo ok")
            val adbAlive = aliveOk && aliveOut.contains("ok")
            val stage2Output = listOf(wifiOut, devOut).filter { it.isNotBlank() }.joinToString(" | ")
            val stage2SecErr = hasSecurityRestrictionError(stage2Output)

            if (!devActiveAfterStage2) {
                prefs.edit().putBoolean("ola_dev_bypass_enabled", true).apply()
                return DevBypassResult(
                    success = true,
                    message = "Developer Options hidden (Ola bypass active)",
                    reasonCode = "NONE",
                    manufacturer = manufacturer,
                    isDevOptionsActive = false,
                    usedWifiFallback = true,
                    adbAlive = adbAlive
                )
            }

            prefs.edit().putBoolean("ola_dev_bypass_enabled", false).apply()
            return DevBypassResult(
                success = false,
                message = if (isXiaomiBrand) {
                    "Blocked by MIUI/HyperOS security. Enable 'USB debugging (Security settings)' in Developer Options."
                } else {
                    "Device OS prevented hiding Developer Options automatically."
                },
                reasonCode = restrictionCode,
                manufacturer = manufacturer,
                shellError = (if (stage2SecErr || stage2Output.isNotBlank()) stage2Output else stage1ShellOutput).take(240),
                isDevOptionsActive = true,
                usedWifiFallback = true,
                adbAlive = adbAlive
            )
        }

        // Stage 1 failed without SecurityException and tcpip:5555 not active
        prefs.edit().putBoolean("ola_dev_bypass_enabled", false).apply()
        return DevBypassResult(
            success = false,
            message = if (isXiaomiBrand) {
                "Blocked by MIUI/HyperOS security. Enable 'USB debugging (Security settings)' in Developer Options."
            } else {
                "Device OS prevented hiding Developer Options automatically."
            },
            reasonCode = restrictionCode,
            manufacturer = manufacturer,
            shellError = stage1ShellOutput.take(240),
            isDevOptionsActive = devActiveAfterStage1,
            usedWifiFallback = false,
            adbAlive = isConnected
        )
    }

    fun setDeveloperOptionsBypass(
        context: Context,
        hideDevOptions: Boolean,
        callback: ((DevBypassResult) -> Unit)? = null
    ) {
        scope.launch {
            val res = try {
                executeDeveloperOptionsHideStage1And2(context, hideDevOptions)
            } catch (e: Exception) {
                Log.w(TAG, "setDeveloperOptionsBypass error: ${e.message}")
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                if (hideDevOptions) {
                    prefs.edit().putBoolean("ola_dev_bypass_enabled", false).apply()
                }
                DevBypassResult(
                    success = false,
                    message = "Error: ${e.message}",
                    reasonCode = if (isXiaomiOrRedmiDevice()) "XIAOMI_SECURITY_RESTRICTION" else "OEM_RESTRICTION",
                    manufacturer = getDeviceManufacturerLabel(),
                    shellError = (e.message ?: "").take(240),
                    isDevOptionsActive = isDeveloperOptionsEnabled(context),
                    adbAlive = isConnected
                )
            }
            withContext(Dispatchers.Main) {
                callback?.invoke(res)
            }
        }
    }

    fun tap(x: Float, y: Float): Boolean {
        tapAsync(x, y, null)
        return true
    }

    fun swipe(startX: Float, startY: Float, endX: Float, endY: Float, durationMs: Int = 300): Boolean {
        swipeAsync(startX, startY, endX, endY, durationMs, null)
        return true
    }

    fun tapAsync(x: Float, y: Float, callback: ((Boolean) -> Unit)? = null) {
        scope.launch {
            val ok = executeShell("input tap ${x.toInt()} ${y.toInt()}")
            withContext(Dispatchers.Main) {
                callback?.invoke(ok)
            }
        }
    }

    fun tapTripleAsync(x: Float, y: Float) {
        val ix = x.toInt()
        val iy = y.toInt()
        val cmd = "input tap $ix $iy; input tap $ix $iy; input tap $ix $iy"
        scope.launch {
            executeShell(cmd)
        }
    }

    fun swipeAsync(
        startX: Float,
        startY: Float,
        endX: Float,
        endY: Float,
        durationMs: Int = 300,
        callback: ((Boolean) -> Unit)? = null
    ) {
        scope.launch {
            val ok = executeShell(
                "input swipe ${startX.toInt()} ${startY.toInt()} ${endX.toInt()} ${endY.toInt()} $durationMs"
            )
            withContext(Dispatchers.Main) {
                callback?.invoke(ok)
            }
        }
    }

    fun executeShellWithOutput(command: String): Pair<Boolean, String> {
        val ctx = appContext ?: return Pair(false, "No app context")
        val port = connectPort
        if (port <= 0) return Pair(false, "Invalid ADB port")

        try {
            val mgr = getOrConnectManager(ctx, port)
            val stream: AdbStream = mgr.openStream("shell:$command\n")
            val output = try {
                val bytes = stream.openInputStream().use { it.readBytes() }
                String(bytes, Charsets.UTF_8).trim()
            } catch (_: Exception) {
                ""
            }
            try {
                stream.close()
            } catch (_: Exception) {}
            Log.d(TAG, "ADB Shell executed: $command | out=${output.take(120)}")
            return Pair(true, output)
        } catch (e: Exception) {
            Log.w(TAG, "ADB Shell error: ${e.message}. Reconnecting...")
            try {
                managerInstance?.disconnect()
            } catch (_: Exception) {}
            managerInstance = null

            return try {
                val mgr = getOrConnectManager(ctx, port)
                val stream: AdbStream = mgr.openStream("shell:$command\n")
                val output = try {
                    val bytes = stream.openInputStream().use { it.readBytes() }
                    String(bytes, Charsets.UTF_8).trim()
                } catch (_: Exception) {
                    ""
                }
                try {
                    stream.close()
                } catch (_: Exception) {}
                Pair(true, output)
            } catch (e2: Exception) {
                Log.e(TAG, "ADB retry failed: ${e2.message}", e2)
                isRawAdbConnected = false
                ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    .edit().putBoolean("adb_is_connected", false).apply()
                Pair(false, e2.message ?: "ADB shell retry failed")
            }
        }
    }

    fun executeShell(command: String): Boolean {
        val ctx = appContext ?: return false
        val port = connectPort
        if (port <= 0) return false

        try {
            val mgr = getOrConnectManager(ctx, port)
            val stream: AdbStream = mgr.openStream("shell:$command\n")
            try {
                stream.openInputStream().use { it.readBytes() }
            } catch (_: Exception) {}
            try {
                stream.close()
            } catch (_: Exception) {}
            Log.d(TAG, "ADB Shell executed: $command")
            return true
        } catch (e: Exception) {
            Log.w(TAG, "ADB Shell error: ${e.message}. Reconnecting...")
            try {
                managerInstance?.disconnect()
            } catch (_: Exception) {}
            managerInstance = null

            return try {
                val mgr = getOrConnectManager(ctx, port)
                val stream: AdbStream = mgr.openStream("shell:$command\n")
                try {
                    stream.openInputStream().use { it.readBytes() }
                } catch (_: Exception) {}
                try {
                    stream.close()
                } catch (_: Exception) {}
                true
            } catch (e2: Exception) {
                Log.e(TAG, "ADB retry failed: ${e2.message}", e2)
                isRawAdbConnected = false
                ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    .edit().putBoolean("adb_is_connected", false).apply()
                false
            }
        }
    }

    fun disconnect(context: Context) {
        isRawAdbConnected = false
        connectPort = -1
        try {
            managerInstance?.disconnect()
        } catch (_: Exception) {}
        managerInstance = null

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean("adb_is_connected", false)
            .remove("adb_connect_port")
            .apply()
    }
}
