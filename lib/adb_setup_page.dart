import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'main.dart';

class AdbSetupPage extends StatefulWidget {
  const AdbSetupPage({super.key});

  @override
  State<AdbSetupPage> createState() => _AdbSetupPageState();
}

class _AdbSetupPageState extends State<AdbSetupPage> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const MethodChannel _channel = MethodChannel('com.summa.app/core');

  static const bool _showDisconnectAdbButton = false;

  // Status variables
  bool _isLoading = true;
  bool _isActionLoading = false;
  bool _isAutoSetupRunning = false;
  bool _isAdbConnected = false;
  int _adbConnectPort = -1;
  bool _isTcpip5555 = false;
  bool _olaDevBypassEnabled = false;
  bool _isWifiConnected = false;
  bool _isDevOptionsEnabled = false;
  bool _isUsbDebuggingEnabled = false;
  bool _isWirelessDebuggingEnabled = false;
  bool _isAuthTimeoutDisabled = false;

  // Action feedback message
  String? _feedbackMessage;
  bool _isFeedbackSuccess = false;

  // Direct WiFi ADB Form Controllers
  final TextEditingController _pairingPortCtrl = TextEditingController();
  final TextEditingController _pairingCodeCtrl = TextEditingController();
  final TextEditingController _connectPortCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    adbAutoSetupUpdateNotifier.addListener(_onAutoSetupUpdate);
    _refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    adbAutoSetupUpdateNotifier.removeListener(_onAutoSetupUpdate);
    _pairingPortCtrl.dispose();
    _pairingCodeCtrl.dispose();
    _connectPortCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus();
    }
  }

  void _onAutoSetupUpdate() {
    final data = adbAutoSetupUpdateNotifier.value;
    if (!mounted || data == null) return;
    final bool isRunning = data['isRunning'] == true;
    final bool success = data['success'] == true;
    final bool isPairedOnly = data['isPairedOnly'] == true;
    final String msg = data['message']?.toString() ?? '';

    setState(() {
      _isAutoSetupRunning = isRunning;
      if (!isRunning && msg.isNotEmpty) {
        _feedbackMessage = msg;
        _isFeedbackSuccess = success;
      }
    });

    if (!isRunning) {
      if (success) {
        HapticFeedback.heavyImpact();
      }
      _refreshStatus();
      if (!success && msg.isNotEmpty && !msg.contains('stopped by user')) {
        _showAutoSetupDiagnosticDialog(
          title: isTamil ? 'AI Auto-Setup தோல்வி (Debug விவரம்)' : 'AI Auto-Setup Diagnostic',
          message: msg,
          isError: true,
        );
      } else if (isPairedOnly && msg.isNotEmpty) {
        _showAutoSetupDiagnosticDialog(
          title: isTamil ? 'Pairing வெற்றி! Main Port உள்ளிடவும்' : 'Device Paired! Enter Main Port',
          message: msg,
          isError: false,
        );
      }
    }
  }

  void _showAutoSetupDiagnosticDialog({
    required String title,
    required String message,
    required bool isError,
  }) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppThemeColors.dialogBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
              color: isError ? const Color(0xFFEF4444) : const Color(0xFF00E5FF),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(color: AppThemeColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ],
        ),
        content: SelectableText(
          message,
          style: TextStyle(
            color: AppThemeColors.textSecondary,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: Text(isTamil ? 'நகலெடு' : 'Copy'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: message));
              Navigator.pop(ctx);
            },
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00E5FF),
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _refreshStatus() async {
    setState(() => _isLoading = true);
    try {
      final adbRes = await _channel.invokeMethod<Map>('getAdbStatus');
      final bypassRes = await _channel.invokeMethod<Map>('getOlaDevBypassStatus');
      final prereqRes = await _channel.invokeMethod<Map>('getAdbPrerequisites');

      if (mounted) {
        setState(() {
          if (adbRes != null) {
            _isAdbConnected = adbRes['isConnected'] == true;
            _adbConnectPort = (adbRes['connectPort'] as int?) ?? -1;
            _isTcpip5555 = adbRes['isTcpip5555'] == true;

            if (_adbConnectPort > 0 && _connectPortCtrl.text.isEmpty) {
              _connectPortCtrl.text = '$_adbConnectPort';
            }
            if (adbRes['olaDevBypassEnabled'] != null) {
              _olaDevBypassEnabled = adbRes['olaDevBypassEnabled'] == true;
            }
          }

          if (bypassRes != null) {
            _olaDevBypassEnabled = bypassRes['isBypassEnabled'] == true;
          }

          if (prereqRes != null) {
            _isWifiConnected = prereqRes['isWifiConnected'] == true;
            _isDevOptionsEnabled = prereqRes['isDevOptionsEnabled'] == true;
            _isUsbDebuggingEnabled = prereqRes['isUsbDebuggingEnabled'] == true;
            _isWirelessDebuggingEnabled = prereqRes['isWirelessDebuggingEnabled'] == true;
            _isAuthTimeoutDisabled = prereqRes['isAuthTimeoutDisabled'] == true;
          }

          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _setFeedback(String msg, bool success) {
    if (!mounted) return;
    setState(() {
      _feedbackMessage = msg;
      _isFeedbackSuccess = success;
    });
  }

  Future<void> _openWifiSettings() async {
    try {
      await _channel.invokeMethod<bool>('openWifiSettings');
    } catch (e) {
      _setFeedback('Error: $e', false);
    }
  }

  Future<void> _openDeviceInfoSettings() async {
    try {
      await _channel.invokeMethod<bool>('openDeviceInfoSettings');
    } catch (e) {
      _setFeedback('Error: $e', false);
    }
  }

  Future<void> _openDeveloperOptions() async {
    try {
      final ok = await _channel.invokeMethod<bool>('openDeveloperOptions') ?? false;
      if (!ok) {
        _setFeedback(
          isTamil ? 'Settings ➔ Developer Options-ஐ நேரடியாகத் திறக்கவும்.' : 'Please open Settings ➔ Developer Options manually.',
          false,
        );
      }
    } catch (e) {
      _setFeedback('Error: $e', false);
    }
  }

  Future<void> _pairAndConnectAdb() async {
    final pairingPort = int.tryParse(_pairingPortCtrl.text.trim()) ?? 0;
    final pairingCode = _pairingCodeCtrl.text.trim();
    final connectPort = int.tryParse(_connectPortCtrl.text.trim()) ?? pairingPort;

    if (pairingPort <= 0 || pairingCode.isEmpty) {
      _setFeedback(
        isTamil ? 'தயவுசெய்து 5-இலக்க Pairing Port மற்றும் 6-இலக்க Code உள்ளிடவும்.' : 'Please enter valid Pairing Port & 6-digit Code.',
        false,
      );
      return;
    }

    setState(() {
      _isActionLoading = true;
      _feedbackMessage = null;
    });

    try {
      final res = await _channel.invokeMethod<Map>('pairAdb', {
        'pairingPort': pairingPort,
        'pairingCode': pairingCode,
        'connectPort': connectPort,
      });

      final success = res?['success'] == true;
      final msg = res?['message']?.toString() ?? '';

      await _refreshStatus();

      if (success || _isAdbConnected) {
        HapticFeedback.heavyImpact();
      }

      _setFeedback(msg, success);
    } catch (e) {
      _setFeedback('ADB Error: $e', false);
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _connectOnlyAdb() async {
    final connectPort = int.tryParse(_connectPortCtrl.text.trim()) ?? 0;
    if (connectPort <= 0) {
      _setFeedback(
        isTamil ? 'தயவுசெய்து சரியான 5-இலக்க Main Connect Port உள்ளிடவும்.' : 'Please enter valid 5-digit Main Connect Port.',
        false,
      );
      return;
    }

    setState(() {
      _isActionLoading = true;
      _feedbackMessage = null;
    });

    try {
      final res = await _channel.invokeMethod<Map>('connectAdbOnly', {
        'connectPort': connectPort,
      });

      final success = res?['success'] == true;
      final msg = res?['message']?.toString() ?? '';

      await _refreshStatus();

      if (success || _isAdbConnected) {
        HapticFeedback.heavyImpact();
      }

      _setFeedback(msg, success);
    } catch (e) {
      _setFeedback('ADB Connect Error: $e', false);
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _disconnectAdb() async {
    setState(() => _isActionLoading = true);
    try {
      await _channel.invokeMethod('disconnectAdb');
      await _refreshStatus();
      _setFeedback(
        isTamil ? 'WiFi ADB இணைப்பு துண்டிக்கப்பட்டது.' : 'WiFi ADB Disconnected.',
        true,
      );
    } catch (e) {
      _setFeedback('Disconnect Error: $e', false);
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _testHardwareTap() async {
    setState(() => _isActionLoading = true);
    try {
      // Tap near screen center
      final media = MediaQuery.of(context);
      final testX = media.size.width / 2;
      final testY = media.size.height / 2;

      final ok = await _channel.invokeMethod<bool>('testAdbTap', {
        'x': testX,
        'y': testY,
      }) ?? false;

      _setFeedback(
        ok
            ? (isTamil ? '✅ ஹார்டுவேர் டச் சோதனை வெற்றி! (Hardware Tap Success)' : '✅ Hardware Tap Tested Successfully!')
            : (isTamil ? 'ஹார்டுவேர் டச் தோல்வி. இணைப்பு உள்ளதா என சரிபார்க்கவும்.' : 'Hardware tap failed. Check connection.'),
        ok,
      );
    } catch (e) {
      _setFeedback('Test Tap Error: $e', false);
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _toggleOlaDevBypass(bool val) async {
    try {
      final res = await _channel.invokeMethod<Map>('setOlaDevBypass', {'enabled': val});
      final bool ok = res?['success'] == true;
      final String msg = (res?['message'] ?? (val ? 'Ola Developer Options Bypass Activated' : 'Developer Options Restored')).toString();
      final String reasonCode = (res?['reasonCode'] ?? 'NONE').toString();
      final String manufacturer = (res?['manufacturer'] ?? '').toString();
      final String shellError = (res?['shellError'] ?? '').toString();

      _setFeedback(msg, ok);
      await _refreshStatus();
      if (!mounted) return;

      if (!ok && (reasonCode == 'XIAOMI_SECURITY_RESTRICTION' || reasonCode == 'OEM_RESTRICTION')) {
        await showDevBypassRestrictionDialog(
          context,
          _channel,
          reasonCode: reasonCode,
          manufacturer: manufacturer,
          shellError: shellError,
        );
      }
    } catch (e) {
      _setFeedback('Bypass Error: $e', false);
    }
  }

  Future<void> _startAiAutoSetup() async {
    try {
      final bool isAccEnabled = await _channel.invokeMethod<bool>('isServiceEnabled') ?? false;
      if (!mounted) return;
      if (!isAccEnabled) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppThemeColors.dialogBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.accessibility_new_rounded, color: Color(0xFFFF5252)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isTamil ? 'Accessibility சேவை தேவை' : 'Accessibility Required',
                    style: TextStyle(color: AppThemeColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
            content: Text(
              isTamil
                  ? 'AI Auto-Setup இயங்க முதலில் SUMMA Accessibility சேவையை ON செய்ய வேண்டும்.'
                  : 'Please enable the SUMMA Accessibility Service first so AI Auto-Setup can configure settings for you.',
              style: TextStyle(color: AppThemeColors.textSecondary, fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isTamil ? 'ரத்து' : 'Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFCC00), foregroundColor: Colors.black),
                onPressed: () {
                  Navigator.pop(ctx);
                  _channel.invokeMethod('openAccessibilitySettings');
                },
                child: Text(isTamil ? 'Accessibility திறக்க' : 'Open Accessibility', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
        return;
      }

      final bool wifiConnected = await _channel.invokeMethod<bool>('isWifiConnected') ?? false;
      if (!mounted) return;
      if (!wifiConnected) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppThemeColors.dialogBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.wifi_off_rounded, color: Color(0xFFFF9800)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isTamil ? 'Wi-Fi / Hotspot தேவை' : 'Wi-Fi Connection Required',
                    style: TextStyle(color: AppThemeColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
            content: Text(
              isTamil
                  ? 'Wireless Debugging ஆன் செய்ய முதலில் உங்கள் போனை 2-வது போனின் Hotspot அல்லது Wi-Fi-ல் இணைக்கவும்.'
                  : 'Wireless Debugging requires Wi-Fi. Please connect to your secondary phone hotspot or Wi-Fi first.',
              style: TextStyle(color: AppThemeColors.textSecondary, fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isTamil ? 'ரத்து' : 'Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00E5FF), foregroundColor: Colors.black),
                onPressed: () {
                  Navigator.pop(ctx);
                  _channel.invokeMethod('openWifiSettings');
                },
                child: Text(isTamil ? 'Wi-Fi Settings திறக்க' : 'Open Wi-Fi Settings', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
        return;
      }

      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppThemeColors.dialogBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.smart_toy_rounded, color: Color(0xFF00E5FF)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isTamil ? 'AI Auto-Setup தொடங்க தயாரா?' : 'Ready for AI Auto-Setup?',
                  style: TextStyle(color: AppThemeColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: Text(
            isTamil
                ? '1. முதலில் உங்கள் போனில் Wireless debugging திரைக்குச் செல்லவும் (Developer Options-ல் இருக்கும்).\n\n'
                  '2. நீங்கள் அந்தத் திரைக்குச் சென்ற உடனே AI தானாக "Pair device with pairing code" கிளிக் செய்து, Code & Port படித்து Wi-Fi ADB இணைத்துவிடும்.\n\n'
                  '3. மேலே சிவப்பு STOP பட்டன் எப்போதும் இருக்கும்; தேவைப்பட்டால் உடனே நிறுத்தலாம்.'
                : '1. Manually navigate to the Wireless debugging screen (inside Developer Options).\n\n'
                  '2. As soon as you open it, AI will automatically tap "Pair device with pairing code", read the Code & Port, and connect Wi-Fi ADB.\n\n'
                  '3. A red STOP button stays on top so you can cancel anytime.',
            style: TextStyle(color: AppThemeColors.textSecondary, fontSize: 12.5, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isTamil ? 'ரத்து' : 'Cancel'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00E5FF),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: Text(
                isTamil ? 'தொடங்கு (Start)' : 'Start Now',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;

      setState(() {
        _isAutoSetupRunning = true;
        _feedbackMessage = null;
      });

      final res = await _channel.invokeMethod<Map>('startWifiAdbAutoSetup');
      if (mounted && res != null && res['started'] != true) {
        setState(() => _isAutoSetupRunning = false);
        final reason = res['reason']?.toString() ?? '';
        _setFeedback(
          reason == 'WIFI_OFF'
              ? (isTamil ? 'முதலில் Wi-Fi / Hotspot இணைக்கவும்.' : 'Connect Wi-Fi/Hotspot first.')
              : (isTamil ? 'Auto-Setup தொடங்க முடியவில்லை. Accessibility ON உள்ளதா எனப் பார்க்கவும்.' : 'Could not start Auto-Setup. Verify Accessibility is ON.'),
          false,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isAutoSetupRunning = false);
        _setFeedback('Auto-Setup Error: $e', false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isHardwareTouchReady = _isAdbConnected;

    return Scaffold(
      backgroundColor: AppThemeColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppThemeColors.appBarBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppThemeColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isTamil ? 'Wi-Fi ADB செட்டப்' : 'Wi-Fi ADB Setup',
          style: TextStyle(
            color: AppThemeColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            tooltip: isTamil ? 'புதுப்பி' : 'Refresh',
            icon: _isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFFFCC00)),
                  )
                : const Icon(Icons.refresh, color: Color(0xFFFFCC00)),
            onPressed: _refreshStatus,
          ),
        ],
      ),
      body: Column(
        children: [
          // ── TOP LIVE STATUS HERO CARD ──
          _buildLiveStatusHero(isHardwareTouchReady),

          // ── WI-FI ADB SETUP BODY ──
          Expanded(
            child: _buildWifiAdbTab(),
          ),
        ],
      ),
    );
  }

  // ── HERO STATUS BANNER ──
  Widget _buildLiveStatusHero(bool isHardwareReady) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isHardwareReady
            ? (isDarkMode ? const Color(0xFF0D2818) : const Color(0xFFDCFCE7))
            : (isDarkMode ? const Color(0xFF261818) : const Color(0xFFFEE2E2)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHardwareReady ? const Color(0xFF00C853) : const Color(0xFFEF4444).withOpacity(0.5),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isHardwareReady ? const Color(0xFF00C853).withOpacity(0.2) : Colors.red.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isHardwareReady ? Icons.check_circle : Icons.warning_amber_rounded,
                  color: isHardwareReady ? const Color(0xFF00C853) : const Color(0xFFEF4444),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isAdbConnected
                          ? (isTamil ? '📡 WIFI ADB இணைக்கப்பட்டுள்ளது' : '📡 WIFI ADB CONNECTED')
                          : (isTamil ? '⭕ ஹார்டுவேர் டச் ஆஃப்-ல் உள்ளது' : '⭕ HARDWARE TOUCH OFF'),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: isHardwareReady
                            ? (isDarkMode ? const Color(0xFF4ADE80) : const Color(0xFF166534))
                            : (isDarkMode ? const Color(0xFFF87171) : const Color(0xFF991B1B)),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isAdbConnected
                          ? (_isTcpip5555
                              ? 'Connected (Offline Ready • Port 5555)'
                              : 'Connected (Wi-Fi Only • Keep Wi-Fi ON)')
                          : (isTamil ? 'Ola & Uber-ல் பிளாக் ஆகாமல் கிளிக் செய்ய கீழே Wi-Fi ADB-ஐ இணைக்கவும்' : 'Connect Wi-Fi ADB below to bypass bot-detection'),
                      style: TextStyle(
                        fontSize: 11,
                        color: isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Feedback Message Banner inside Hero if active
          if (_feedbackMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _isFeedbackSuccess
                    ? const Color(0xFF00C853).withOpacity(0.15)
                    : const Color(0xFFEF4444).withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _isFeedbackSuccess ? const Color(0xFF00C853) : const Color(0xFFEF4444),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isFeedbackSuccess ? Icons.verified : Icons.info_outline,
                    color: _isFeedbackSuccess ? const Color(0xFF00C853) : const Color(0xFFEF4444),
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _feedbackMessage!,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _isFeedbackSuccess
                            ? (isDarkMode ? const Color(0xFF86EFAC) : const Color(0xFF166534))
                            : (isDarkMode ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildWifiAdbTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // ── 1. PROMINENT SUCCESS CARD WHEN CONNECTED ──
        if (_isAdbConnected) ...[
          _buildWifiAdbSuccessCard(),
        ],

        // Info Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppThemeColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFFFFCC00), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isTamil ? 'Wi-Fi ADB + Offline Persistence (Port 5555)' : 'Wi-Fi ADB + Offline Persistence (Port 5555)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppThemeColors.textPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isTamil
                    ? 'ஒருமுறை Wi-Fi ADB மூலம் இணைத்தவுடன், SUMMA தானாகவே Port 5555 (127.0.0.1)-க்கு மாறிவிடும். அதன்பின் Wi-Fi-ஐ ஆஃப் செய்து Mobile Data-விலும் ஓட்டலாம்!'
                    : 'Once connected via Wi-Fi ADB, SUMMA automatically switches to Port 5555 (127.0.0.1) so you can turn OFF Wi-Fi and drive on Mobile Data.',
                style: TextStyle(fontSize: 11.5, color: isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // ── INTERACTIVE 6-STEP SETUP CHECKLIST ──
        _buildInteractiveSetupChecklist(),

        const SizedBox(height: 14),

        // ── AI AUTOMATION AUTO-SETUP CARD (Wi-Fi ADB Tab Only) ──
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDarkMode
                  ? [const Color(0xFF0A1F38), const Color(0xFF111C33)]
                  : [const Color(0xFFE0F7FA), const Color(0xFFEFF6FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.7), width: 1.4),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.14),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.smart_toy_rounded, color: Color(0xFF00E5FF), size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isTamil ? 'AI Automation Auto-Setup' : 'AI Automation Auto-Setup',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color: AppThemeColors.textPrimary,
                          ),
                        ),
                        Text(
                          isTamil ? 'ஒரே கிளிக்கில் Ola & Uber தானியங்கி செட்டப்' : 'One-click automatic setup for Ola & Uber',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF00E5FF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                isTamil
                    ? 'Wireless debugging திரைக்குச் சென்றதும், Code & Port டைப் செய்யத் தேவையில்லாமல் நமது AI தானாகவே "Pair device with pairing code" கிளிக் செய்து Wi-Fi ADB இணைத்துத் தரும்.'
                    : 'Simply open the Wireless debugging screen—our AI will automatically tap "Pair device with pairing code", read the Code & Port, and connect Wi-Fi ADB for you.',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: isDarkMode ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isAutoSetupRunning ? const Color(0xFFEF4444) : const Color(0xFF00E5FF),
                    foregroundColor: _isAutoSetupRunning ? Colors.white : Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  icon: Icon(_isAutoSetupRunning ? Icons.stop_rounded : Icons.auto_awesome_rounded, size: 18),
                  label: Text(
                    _isAutoSetupRunning
                        ? (isTamil ? 'நிறுத்து (Stop AI Setup)' : 'Stop AI Auto-Setup')
                        : (isTamil ? 'AI Automation Auto-Setup தொடங்கு' : 'AI Automation Auto-Setup'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  onPressed: _isAutoSetupRunning
                      ? () async {
                          await _channel.invokeMethod('stopWifiAdbAutoSetup');
                          if (mounted) setState(() => _isAutoSetupRunning = false);
                        }
                      : _startAiAutoSetup,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Steps instructions
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF151C28) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppThemeColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isTamil ? '📖 எளிய வழிமுறைகள் (Steps):' : '📖 Simple Steps:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppThemeColors.textPrimary),
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF3B82F6),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.settings, size: 15),
                    label: Text(
                      isTamil ? 'Settings திறக்க' : 'Open Settings',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    onPressed: _openDeveloperOptions,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isTamil
                    ? '1️⃣ Phone Settings ➔ Developer Options ➔ Wireless Debugging ஆன் செய்யவும்.\n'
                      '2️⃣ "Pair device with pairing code" தொடவும் (Split-screen பயன்படுத்தலாம்).\n'
                      '3️⃣ பாப்-அப்பில் காட்டும் 5-இலக்க Pairing Port & 6-இலக்க Code-ஐ கீழே டைப் செய்யவும்.\n'
                      '4️⃣ பாப்-அப்-க்கு வெளியே உள்ள 5-இலக்க Main Port-ஐ டைப் செய்து "Pair & Connect" அழுத்தவும்.\n'
                      '💡 ஏற்கனவே Settings-ல் SUMMA "Paired devices"-ல் இருந்தால், Main Port மட்டும் கொடுத்து "Connect Only" அழுத்தினால் போதும்!'
                    : '1️⃣ Open Settings ➔ Developer Options ➔ Wireless Debugging.\n'
                      '2️⃣ Tap "Pair device with pairing code" (use Split-screen).\n'
                      '3️⃣ Enter 5-digit Pairing Port & 6-digit Code below.\n'
                      '4️⃣ Enter 5-digit Main Port and tap "Pair & Connect".\n'
                      '💡 If already paired, just enter Main Port and tap "Connect Only"!',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.5,
                  color: isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Form Fields
        Text(
          isTamil ? 'இணைப்பு விவரங்களை உள்ளிடவும்:' : 'Enter Connection Details:',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppThemeColors.textPrimary),
        ),
        const SizedBox(height: 10),

        // Pairing Port
        TextField(
          controller: _pairingPortCtrl,
          keyboardType: TextInputType.number,
          style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            labelText: isTamil ? 'Pairing Port (எ.கா: 38491)' : 'Pairing Port (e.g. 38491)',
            labelStyle: TextStyle(color: AppThemeColors.textSecondary, fontSize: 12),
            hintText: '38491',
            prefixIcon: const Icon(Icons.numbers, size: 20),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
        const SizedBox(height: 12),

        // Pairing Code
        TextField(
          controller: _pairingCodeCtrl,
          keyboardType: TextInputType.number,
          style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            labelText: isTamil ? '6-இலக்க Pairing Code (எ.கா: 123456)' : '6-digit Pairing Code (e.g. 123456)',
            labelStyle: TextStyle(color: AppThemeColors.textSecondary, fontSize: 12),
            hintText: '123456',
            prefixIcon: const Icon(Icons.pin, size: 20),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
        const SizedBox(height: 12),

        // Main Connect Port
        TextField(
          controller: _connectPortCtrl,
          keyboardType: TextInputType.number,
          style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            labelText: isTamil ? 'Main Connect Port (பாப்-அப் வெளியே உள்ள போர்ட்)' : 'Main Connect Port (Outside popup on screen)',
            labelStyle: TextStyle(color: AppThemeColors.textSecondary, fontSize: 12),
            hintText: '41235',
            prefixIcon: const Icon(Icons.lan, size: 20),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),

        const SizedBox(height: 16),

        // Action Buttons Row
        Row(
          children: [
            Expanded(
              flex: 3,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFCC00),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: _isActionLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                      )
                    : const Icon(Icons.link, size: 18),
                label: Text(
                  isTamil ? 'Pair & Connect' : 'Pair & Connect',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                onPressed: _isActionLoading ? null : _pairAndConnectAdb,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF3B82F6),
                  side: const BorderSide(color: Color(0xFF3B82F6)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.bolt, size: 16),
                label: Text(
                  isTamil ? 'Connect Only' : 'Connect Only',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                onPressed: _isActionLoading ? null : _connectOnlyAdb,
              ),
            ),
          ],
        ),

        if (_showDisconnectAdbButton && _isAdbConnected) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFEF4444),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.link_off, size: 16),
              label: Text(
                isTamil ? 'ADB இணைப்பைத் துண்டி (Disconnect)' : 'Disconnect ADB',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
              onPressed: _isActionLoading ? null : _disconnectAdb,
            ),
          ),
        ],

        const SizedBox(height: 16),
        _buildDiagnosticSection(),
        const SizedBox(height: 16),
        _buildFaqSection(),
      ],
    );
  }

  // ── WIFI ADB SUCCESS HERO CARD ──
  Widget _buildWifiAdbSuccessCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDarkMode
              ? [const Color(0xFF0F2B38), const Color(0xFF164E63)]
              : [const Color(0xFFE0F2FE), const Color(0xFFBAE6FD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF0284C7), width: 2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0284C7).withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: Color(0xFF0284C7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lan, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTamil ? '🎉 WiFi ADB இணைக்கப்பட்டுள்ளது!' : '🎉 WiFi ADB Connected!',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDarkMode ? Colors.white : const Color(0xFF0C4A6E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isTamil
                          ? 'Port: $_adbConnectPort • ஹார்டுவேர் டச் & Ola Bypass தயார்'
                          : 'Port: $_adbConnectPort • Hardware touch & Ola Bypass ready',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDarkMode ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.touch_app, size: 16),
                  label: Text(
                    isTamil ? 'டச் டெஸ்ட் செய்' : 'Test Touch',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  onPressed: _testHardwareTap,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFCC00),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.home, size: 16),
                  label: Text(
                    isTamil ? 'ஹோம் ஸ்கிரீன் செல்' : 'Go to Home',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── DIAGNOSTIC & OLA BYPASS SECTION ──
  Widget _buildDiagnosticSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppThemeColors.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppThemeColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isTamil ? '🛠️ கருவிகள் & பரிசோதனை (Tools):' : '🛠️ Diagnostic Tools:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppThemeColors.textPrimary),
          ),
          const SizedBox(height: 10),

          // Test Hardware Tap
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTamil ? 'ஹார்டுவேர் டச் சோதனை (Test Tap)' : 'Test Hardware Tap',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppThemeColors.textPrimary),
                    ),
                    Text(
                      isTamil ? 'டச் சரியாக வேலை செய்கிறதா என்று சோதிக்கவும்' : 'Simulate a hardware tap to verify connection',
                      style: TextStyle(fontSize: 10.5, color: AppThemeColors.textSecondary),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.touch_app, size: 15),
                label: Text(
                  isTamil ? 'சோதனை செய்' : 'Test Tap',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
                onPressed: _isActionLoading ? null : _testHardwareTap,
              ),
            ],
          ),

          const Divider(height: 20),

          // Ola Developer Options Bypass
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTamil ? 'Ola Developer Options Bypass' : 'Ola Developer Options Bypass',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppThemeColors.textPrimary),
                    ),
                    Text(
                      isTamil ? 'Ola இயங்கும்போது Developer Options-ஐ தானாக மறைக்கும்' : 'Hides Developer Options while Ola is open',
                      style: TextStyle(fontSize: 10.5, color: AppThemeColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _olaDevBypassEnabled,
                activeColor: const Color(0xFFFFCC00),
                onChanged: _toggleOlaDevBypass,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── FAQ SECTION ──
  Widget _buildFaqSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppThemeColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.help_outline, color: Color(0xFFFFCC00), size: 18),
              const SizedBox(width: 8),
              Text(
                isTamil ? 'அடிக்கடி கேட்கப்படும் கேள்விகள் (FAQ):' : 'Frequently Asked Questions (FAQ):',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppThemeColors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildFaqItem(
            isTamil ? 'Wi-Fi-ஐ எப்போது ஆஃப் செய்யலாம்?' : 'Can I turn off Wi-Fi after setup?',
            isTamil
                ? 'இணைப்பு நிலை "Connected (Offline Ready • Port 5555)" எனக் காட்டினால், நீங்கள் உடனே Wi-Fi-ஐ ஆஃப் செய்து Mobile Data-வில் வண்டி ஓட்டலாம்! "Wi-Fi Only" எனக் காட்டினால் மட்டும் Wi-Fi ஆன்-ல் இருக்க வேண்டும்.'
                : 'When status shows "Connected (Offline Ready • Port 5555)", you can turn OFF Wi-Fi and drive on Mobile Data! Only keep Wi-Fi ON if status shows "Wi-Fi Only".',
          ),
          _buildFaqItem(
            isTamil ? 'மொபைலை Switch Off / Restart செய்தால் என்ன நடக்கும்?' : 'What happens if phone restarts?',
            isTamil
                ? 'போனை அணைத்து ஆன் செய்தால் Port 5555 நின்றுவிடும். அப்போது மட்டும் ஒருமுறை Wi-Fi ADB-இல் மீண்டும் இணைக்கவும்; Accessibility அனுமதி நிரந்தரமாக இருக்கும்.'
                : 'Android resets ADB on reboot. Simply reconnect Wi-Fi ADB once after a restart; your Accessibility permission remains granted permanently.',
          ),
          _buildFaqItem(
            isTamil ? 'Ola & Uber-ல் இது ஏன் தேவைப்படுகிறது?' : 'Why is ADB needed in Ola & Uber?',
            isTamil
                ? 'சாதாரண ஆட்டோ கிளிக்கர் சாப்ட்வேர் டச்சுகளை Ola & Uber எளிதாகக் கண்டுபிடித்து பிளாக் செய்யும். Wi-Fi ADB மூலம் கொடுக்கப்படும் டச், மனித விரல் தொடுதலைப் போன்ற ரியல் ஹார்டுவேர் டச் என்பதால் பிளாக் ஆகாது.'
                : 'Ola & Uber block simulated accessibility clicks. Wi-Fi ADB provides true hardware touch events that bypass anti-bot checks.',
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveSetupChecklist() {
    final bool devOptionsReady = _isDevOptionsEnabled || _olaDevBypassEnabled;
    final int doneCount = [
      _isWifiConnected,
      devOptionsReady,
      _isUsbDebuggingEnabled,
      _isWirelessDebuggingEnabled,
      _isAuthTimeoutDisabled,
      _isAdbConnected,
    ].where((e) => e).length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppThemeColors.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: doneCount == 6
              ? const Color(0xFF00C853).withValues(alpha: 0.5)
              : AppThemeColors.cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.checklist_rounded, color: Color(0xFFFFCC00), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isTamil ? 'படிப்படியான ADB செட்டப் பட்டியல்' : 'Step-by-Step Setup Checklist',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppThemeColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: doneCount == 6
                      ? const Color(0xFF00C853).withValues(alpha: 0.15)
                      : const Color(0xFFFFCC00).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$doneCount / 6',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: doneCount == 6 ? const Color(0xFF00C853) : const Color(0xFFFFCC00),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildChecklistStepCard(
            stepNumber: 1,
            title: isTamil ? 'Wi-Fi (அல்லது Hotspot) இணைக்கவும்' : 'Connect to Wi-Fi (or Hotspot)',
            subtitle: _isWifiConnected
                ? (isTamil ? 'Wi-Fi இணைக்கப்பட்டுள்ளது' : 'Wi-Fi is connected')
                : (isTamil ? 'செட்டப் செய்ய Wi-Fi-ஐ ஆன் செய்யவும்' : 'Turn ON Wi-Fi to start setup'),
            isDone: _isWifiConnected,
            actionLabel: isTamil ? 'Wi-Fi' : 'Open Wi-Fi',
            onAction: _openWifiSettings,
          ),
          _buildChecklistStepCard(
            stepNumber: 2,
            title: isTamil ? 'Developer Options இயக்கு' : 'Enable Developer Options',
            subtitle: devOptionsReady
                ? (_olaDevBypassEnabled && !_isDevOptionsEnabled
                    ? (isTamil ? 'தயார் (Ola Bypass இயக்கப்பட்டது)' : 'Ready (Ola Bypass Active)')
                    : (isTamil ? 'Developer Options இயக்கப்பட்டுள்ளது' : 'Developer Options enabled'))
                : (isTamil ? 'Build Number-ஐ 7 முறை தட்டவும்' : 'Tap Build Number 7 times'),
            isDone: devOptionsReady,
            actionLabel: isTamil ? 'About Phone' : 'About Phone',
            onAction: _openDeviceInfoSettings,
          ),
          _buildChecklistStepCard(
            stepNumber: 3,
            title: isTamil ? 'USB Debugging இயக்கு' : 'Enable USB Debugging',
            subtitle: _isUsbDebuggingEnabled
                ? (isTamil ? 'USB Debugging ஆன்-ல் உள்ளது' : 'USB Debugging is ON')
                : (isTamil ? 'Developer Options-இல் USB Debugging ஆன் செய்யவும்' : 'Turn ON USB Debugging in Developer Options'),
            isDone: _isUsbDebuggingEnabled,
            actionLabel: isTamil ? 'Dev Options' : 'Open Dev',
            onAction: _openDeveloperOptions,
          ),
          _buildChecklistStepCard(
            stepNumber: 4,
            title: isTamil ? 'Wireless Debugging இயக்கு' : 'Enable Wireless Debugging',
            subtitle: _isWirelessDebuggingEnabled
                ? (isTamil ? 'Wireless Debugging ஆன்-ல் உள்ளது' : 'Wireless Debugging is ON')
                : (isTamil ? 'Developer Options-இல் Wireless Debugging ஆன் செய்யவும்' : 'Turn ON Wireless Debugging in Developer Options'),
            isDone: _isWirelessDebuggingEnabled,
            actionLabel: isTamil ? 'Dev Options' : 'Open Dev',
            onAction: _openDeveloperOptions,
          ),
          _buildChecklistStepCard(
            stepNumber: 5,
            title: isTamil ? 'ADB Authorization Timeout முடக்கு' : 'Disable ADB Authorization Timeout',
            subtitle: _isAuthTimeoutDisabled
                ? (isTamil ? 'Authorization Timeout முடக்கப்பட்டுள்ளது' : 'Authorization timeout disabled')
                : (isTamil ? '"Disable adb authorization timeout" ஆன் செய்யவும்' : 'Enable "Disable adb authorization timeout"'),
            isDone: _isAuthTimeoutDisabled,
            actionLabel: isTamil ? 'Dev Options' : 'Open Dev',
            onAction: _openDeveloperOptions,
          ),
          _buildChecklistStepCard(
            stepNumber: 6,
            title: isTamil ? 'Wi-Fi ADB Pair & Connect' : 'Pair & Connect Wi-Fi ADB',
            subtitle: _isAdbConnected
                ? (_isTcpip5555
                    ? 'Connected (Offline Ready )'
                    : 'Connected (Wi-Fi Only • Keep Wi-Fi ON)')
                : (isTamil ? 'கீழே உள்ள AI Auto-Setup அல்லது Manual Pair பயன்படுத்தவும்' : 'Use AI Auto-Setup or Manual Pair below'),
            isDone: _isAdbConnected,
            actionLabel: null,
            onAction: null,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildChecklistStepCard({
    required int stepNumber,
    required String title,
    required String subtitle,
    required bool isDone,
    required String? actionLabel,
    required VoidCallback? onAction,
    bool isLast = false,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: isLast ? 0 : 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: isDone
            ? (isDarkMode ? const Color(0xFF0D2818) : const Color(0xFFF0FDF4))
            : (isDarkMode ? const Color(0xFF141D2E) : const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDone
              ? const Color(0xFF00C853).withValues(alpha: 0.4)
              : AppThemeColors.cardBorder,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isDone ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            color: isDone ? const Color(0xFF00C853) : const Color(0xFFFF9800),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$stepNumber. $title',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppThemeColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: isDone
                        ? (isDarkMode ? const Color(0xFF86EFAC) : const Color(0xFF15803D))
                        : AppThemeColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (!isDone && actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFCC00),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: const Size(0, 30),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: onAction,
              child: Text(
                actionLabel,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── HELPER WIDGETS ──
  Widget _buildBulletItem(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF00C853)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11.5,
                color: isDarkMode ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepCard({
    required String stepNum,
    required String title,
    required String description,
    Widget? action,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppThemeColors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppThemeColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFCC00),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  stepNum,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppThemeColors.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 34),
            child: Text(
              description,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF475569),
              ),
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 34),
              child: action,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFaqItem(String question, String answer) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Q: $question',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: AppThemeColors.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            answer,
            style: TextStyle(
              fontSize: 11,
              height: 1.35,
              color: isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }
}
