import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'adb_setup_page.dart';
import 'main.dart';

class SetupCheckupPage extends StatefulWidget {
  final Future<void> Function()? onOpenPayment;
  final Future<void> Function()? onOpenLocationProfiles;
  final bool initialHasActiveSubscription;
  final bool initialHasUnsavedGlobalFilters;

  const SetupCheckupPage({
    super.key,
    this.onOpenPayment,
    this.onOpenLocationProfiles,
    this.initialHasActiveSubscription = false,
    this.initialHasUnsavedGlobalFilters = false,
  });

  @override
  State<SetupCheckupPage> createState() => _SetupCheckupPageState();
}

class _SetupCheckupPageState extends State<SetupCheckupPage> with WidgetsBindingObserver {
  static const MethodChannel _channel = MethodChannel('com.sikkithu.app/core');

  bool _isLoading = true;
  bool _isAccessibilityEnabled = false;
  bool _isBatteryOptimizationDisabled = false;
  bool _canDrawOverlays = false;
  bool _isNotificationGranted = true;
  bool _isAdbConnected = false;
  bool _isTcpip5555 = false;
  bool _areAnimationsDisabled = false;
  bool _isTogglingAnimations = false;
  bool _hasActiveSubscription = false;
  List<String> _enabledAppIds = [];
  int _activeLocationsCount = 0;
  bool _isSmartFareActive = false;
  bool _hasUnsavedGlobalFilters = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hasActiveSubscription = widget.initialHasActiveSubscription;
    _hasUnsavedGlobalFilters = widget.initialHasUnsavedGlobalFilters;
    _refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus();
    }
  }

  Future<void> _refreshStatus() async {
    try {
      final res = await _channel.invokeMethod<Map>('getSetupCheckupStatus');
      if (!mounted) return;
      if (res != null) {
        final rawApps = res['enabledAppIds'];
        final apps = rawApps is List
            ? rawApps.map((e) => e.toString()).toList()
            : <String>[];
        setState(() {
          _isAccessibilityEnabled = res['isAccessibilityEnabled'] == true;
          _isBatteryOptimizationDisabled = res['isBatteryOptimizationDisabled'] == true;
          _canDrawOverlays = res['canDrawOverlays'] == true;
          _isNotificationGranted = res['isNotificationGranted'] == true;
          _isAdbConnected = res['isAdbConnected'] == true;
          _isTcpip5555 = res['isTcpip5555'] == true;
          _areAnimationsDisabled = res['areAnimationsDisabled'] == true;
          _hasActiveSubscription =
              widget.initialHasActiveSubscription || (res['hasActiveSubscription'] == true);
          _enabledAppIds = apps;
          _activeLocationsCount = (res['activeLocationsCount'] as num?)?.toInt() ?? 0;
          _isSmartFareActive = res['isSmartFareActive'] == true;
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openAccessibility() async {
    try {
      await _channel.invokeMethod('openAccessibilitySettings');
    } catch (_) {}
  }

  Future<void> _requestBatteryOptimization() async {
    try {
      await _channel.invokeMethod('requestIgnoreBatteryOptimization');
    } catch (_) {}
  }

  Future<void> _openOverlaySettings() async {
    try {
      await _channel.invokeMethod('openOverlaySettings');
    } catch (_) {}
  }

  Future<void> _openNotificationSettings() async {
    try {
      await _channel.invokeMethod('openNotificationSettings');
    } catch (_) {}
  }

  Future<void> _toggleAnimations(bool disable) async {
    if (_isTogglingAnimations) return;
    setState(() => _isTogglingAnimations = true);
    try {
      final res = await _channel.invokeMethod<Map>(
        'setSystemAnimationsDisabled',
        {'disable': disable},
      );
      if (!mounted) return;
      if (res?['success'] == true) {
        await _refreshStatus();
        if (!mounted) return;
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              disable
                  ? (isTamil
                      ? '⚡ ವೇಗವಾಗಿ ರೈಡ್ ಸ್ವೀಕರಿಸಲು System Animation ಗಳನ್ನು (0x) ನಿಷ್ಕ್ರಿಯಗೊಳಿಸಲಾಗಿದೆ!'
                      : '⚡ System animations disabled (0x) for faster ride accept!')
                  : (isTamil
                      ? '🔄 System Animation ಗಳನ್ನು ಡೀಫಾಲ್ಟ್‌ಗೆ (1x) ಮರುಸ್ಥಾಪಿಸಲಾಗಿದೆ!'
                      : '🔄 System animations restored to default (1x)!'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            backgroundColor: disable ? const Color(0xFF00C853) : const Color(0xFF0284C7),
            duration: const Duration(seconds: 2),
          ),
        );
      } else {
        try {
          await _channel.invokeMethod('openDeveloperOptions');
        } catch (_) {
          try {
            await _channel.invokeMethod('openAccessibilitySettings');
          } catch (_) {}
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isTamil
                  ? 'Developer Options ನಲ್ಲಿ Animation scale ಗಳನ್ನು ${disable ? "0x (Off)" : "1x"} ಗೆ ಬದಲಾಯಿಸಿ (ಅಥವಾ Accessibility ನಲ್ಲಿ "Remove animations")'
                  : 'Set Animation scales to ${disable ? "0x (Off)" : "1x"} in Developer Options (or "Remove animations" in Accessibility)',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            backgroundColor: const Color(0xFFFF9800),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _isTogglingAnimations = false);
      }
    }
  }

  Future<void> _openAdbSetup() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AdbSetupPage()),
    );
    await _refreshStatus();
  }

  Future<void> _openLocationProfiles() async {
    if (widget.onOpenLocationProfiles != null) {
      await widget.onOpenLocationProfiles!();
    }
    await _refreshStatus();
  }

  Future<void> _openPayment() async {
    if (widget.onOpenPayment != null) {
      await widget.onOpenPayment!();
    }
    await _refreshStatus();
  }

  @override
  Widget build(BuildContext context) {
    final bool hasRouteOrFilter = _activeLocationsCount > 0 || _isSmartFareActive;
    final bool isFilterSavedAndReady = hasRouteOrFilter && !_hasUnsavedGlobalFilters;
    final bool isAnyAppEnabled = _enabledAppIds.isNotEmpty;
    final bool isOlaEnabled = _enabledAppIds.contains('ola');
    final bool isUberEnabled = _enabledAppIds.contains('uber');
    final bool isAdbRequiredAppEnabled = isOlaEnabled || isUberEnabled;
    final String enabledAdbAppsLabel = [
      if (isOlaEnabled) 'OLA',
      if (isUberEnabled) 'Uber',
    ].join(' & ');
    final bool isHardwareReady = _isAdbConnected;

    final List<_CheckupItem> mandatoryItems = [
      _CheckupItem(
        title: isTamil ? 'Accessibility Service' : 'Accessibility Service',
        subtitle: _isAccessibilityEnabled
            ? (isTamil
                ? 'Sikkithu Accessibility ಸೇವೆ ಸಕ್ರಿಯವಾಗಿದೆ'
                : 'Sikkithu Accessibility Service is active')
            : (isTamil
                ? 'ರೈಡ್ ಕಾರ್ಡ್‌ಗಳನ್ನು ಓದಿ ಕ್ಲಿಕ್ ಮಾಡಲು ಇದು ಖಂಡಿತವಾಗಿಯೂ ON ಆಗಿರಬೇಕು'
                : 'Required to read ride cards and trigger auto-clicks'),
        isReady: _isAccessibilityEnabled,
        isWarningOnly: false,
        icon: Icons.accessibility_new_rounded,
        actionLabel: isTamil ? 'ಸಕ್ರಿಯಗೊಳಿಸಿ' : 'Enable',
        onAction: _openAccessibility,
      ),
      _CheckupItem(
        title: isTamil ? 'Battery Optimization ವಿನಾಯಿತಿ' : 'Battery Optimization Disabled',
        subtitle: _isBatteryOptimizationDisabled
            ? (isTamil
                ? 'ಹಿನ್ನೆಲೆ ಕಾರ್ಯನಿರ್ವಹಣೆ ತಡೆಯಿಲ್ಲದೆ (Unrestricted) ಇದೆ'
                : 'Unrestricted background execution enabled')
            : (isTamil
                ? 'ಸ್ವಲ್ಪ ಸಮಯದ ನಂತರ ಫೋನ್ Service ಅನ್ನು ನಿಲ್ಲಿಸದಂತೆ Unrestricted ಇರಿಸಿ'
                : 'Set to Unrestricted so Android does not kill auto-clicker in background'),
        isReady: _isBatteryOptimizationDisabled,
        isWarningOnly: false,
        icon: Icons.battery_charging_full_rounded,
        actionLabel: isTamil ? 'ಸರಿಪಡಿಸಿ' : 'Fix Now',
        onAction: _requestBatteryOptimization,
      ),
      _CheckupItem(
        title: isTamil ? 'Display Over Other Apps (Overlay)' : 'Display Over Other Apps',
        subtitle: _canDrawOverlays
            ? (isTamil
                ? 'ಇತರ ಆ್ಯಪ್‌ಗಳ ಮೇಲೆ ತೋರಿಸುವ ಅನುಮತಿ ನೀಡಲಾಗಿದೆ'
                : 'Overlay permission granted')
            : (isTamil
                ? 'ತೇಲುವ ಐಕಾನ್ ಮತ್ತು ಪರದೆಯ ಮೇಲೆ status ತೋರಿಸಲು ಅನುಮತಿ ಅಗತ್ಯವಿದೆ'
                : 'Needed to display floating status & click highlights reliably'),
        isReady: _canDrawOverlays,
        isWarningOnly: false,
        icon: Icons.layers_rounded,
        actionLabel: isTamil ? 'ಅನುಮತಿ ನೀಡಿ' : 'Allow',
        onAction: _openOverlaySettings,
      ),
      _CheckupItem(
        title: isTamil ? 'Subscription ಸ್ಥಿತಿ' : 'Active Subscription',
        subtitle: _hasActiveSubscription
            ? (isTamil
                ? 'ನಿಮ್ಮ ಯೋಜನೆ ಸಕ್ರಿಯವಾಗಿದೆ'
                : 'Your plan or access is active')
            : (isTamil
                ? 'Auto-Clicker ಕಾರ್ಯನಿರ್ವಹಿಸಲು Subscription ಸಕ್ರಿಯವಾಗಿರಬೇಕು'
                : 'An active subscription is required to accept rides'),
        isReady: _hasActiveSubscription,
        isWarningOnly: false,
        icon: Icons.verified_user_rounded,
        actionLabel: isTamil ? 'Subscribe' : 'Subscribe',
        onAction: _openPayment,
      ),
      _CheckupItem(
        title: isTamil ? 'ಕನಿಷ್ಠ ಒಂದು Ride App ON' : 'Target Ride App Enabled',
        subtitle: isAnyAppEnabled
            ? (isTamil
                ? 'ಚಾಲನೆಯಲ್ಲಿದೆ: ${_enabledAppIds.map((e) => e.toUpperCase()).join(", ")}'
                : 'Enabled: ${_enabledAppIds.map((e) => e.toUpperCase()).join(", ")}')
            : (isTamil
                ? 'Rapido, OLA, Uber, Porter ಅಥವಾ Namma Yatri ನಲ್ಲಿ ಕನಿಷ್ಠ ಒಂದನ್ನು ON ಮಾಡಿ'
                : 'Turn ON at least one app (Rapido, OLA, Uber, Porter, or Namma Yatri) on Home Screen'),
        isReady: isAnyAppEnabled,
        isWarningOnly: false,
        icon: Icons.apps_rounded,
        actionLabel: isTamil ? 'ಆಯ್ಕೆಮಾಡಿ' : 'Select App',
        onAction: () async => Navigator.pop(context, 'scroll_apps'),
      ),
      _CheckupItem(
        title: isTamil ? 'Location Profile / Matching Filter' : 'Location Profile / Matching Filter',
        subtitle: isFilterSavedAndReady
            ? (_isSmartFareActive
                ? (isTamil
                    ? 'Matching Filter (Smart Fare) ಉಳಿಸಿ ON ಮಾಡಲಾಗಿದೆ'
                    : 'Matching Filter (Smart Fare) is saved and ON')
                : (isTamil
                    ? '$_activeLocationsCount ಸ್ಥಳಗಳು (Location Profiles) ಸಕ್ರಿಯವಾಗಿವೆ'
                    : '$_activeLocationsCount active Location Profile(s) configured'))
            : (_hasUnsavedGlobalFilters
                ? (isTamil
                    ? 'ನೀವು ಬದಲಾಯಿಸಿದ Filter ಅನ್ನು ಇನ್ನೂ Save ಮಾಡಿಲ್ಲ!'
                    : 'You have unsaved Filter changes on Home Screen!')
                : (isTamil
                    ? 'ಕನಿಷ್ಠ ಒಂದು Location Profile ಅಥವಾ Matching Filter ಅನ್ನು ON ಮಾಡಿ'
                    : 'Enable at least one Location Profile or turn ON Matching Filter')),
        isReady: isFilterSavedAndReady,
        isWarningOnly: false,
        icon: Icons.gps_fixed_rounded,
        actionLabel: _hasUnsavedGlobalFilters
            ? (isTamil ? 'Save ಮಾಡಿ' : 'Save Filter')
            : (isTamil ? 'ಸೆಟ್ ಮಾಡಿ' : 'Setup'),
        onAction: _hasUnsavedGlobalFilters
            ? () async => Navigator.pop(context, 'scroll_filters')
            : _openLocationProfiles,
      ),
    ];

    final List<_CheckupItem> additionalItems = [
      _CheckupItem(
        title: isTamil ? 'Notifications ಅನುಮತಿ' : 'Notifications Permission',
        subtitle: _isNotificationGranted
            ? (isTamil
                ? 'Service ಮತ್ತು Trip alerts ಅನುಮತಿಸಲಾಗಿದೆ'
                : 'Service & trip notifications are enabled')
            : (isTamil
                ? 'ಲೈವ್ trip alerts & service ಸ್ಥಿತಿ ತಿಳಿಯಲು ಅನುಮತಿ ನೀಡಿ'
                : 'Allow notifications to see live monitoring & trip alerts'),
        isReady: _isNotificationGranted,
        isWarningOnly: true,
        icon: Icons.notifications_active_rounded,
        actionLabel: isTamil ? 'ಸಕ್ರಿಯಗೊಳಿಸಿ' : 'Enable',
        onAction: _openNotificationSettings,
      ),
      _CheckupItem(
        title: isTamil
            ? 'System Animation ಗಳನ್ನು ನಿಷ್ಕ್ರಿಯಗೊಳಿಸಿ (ವೇಗದ ಸ್ವೀಕಾರ)'
            : 'Disable System Animations (Faster Ride Accept)',
        subtitle: _areAnimationsDisabled
            ? (isTamil
                ? 'ON (0x) — Animation ಗಳನ್ನು ನಿಷ್ಕ್ರಿಯಗೊಳಿಸಲಾಗಿದೆ, ರೈಡ್‌ಗಳು ಅತಿ ವೇಗವಾಗಿ ಕಾಣಿಸುತ್ತವೆ'
                : 'ON (0x) — Animations disabled for faster ride accept')
            : (isTamil
                ? 'OFF (1x ಡೀಫಾಲ್ಟ್) — ರೈಡ್ ಕಾರ್ಡ್‌ಗಳು ವೇಗವಾಗಿ ಕಾಣಿಸಲು ON ಮಾಡಿ'
                : 'OFF (1x default) — Turn ON to disable animations for faster auto-accept'),
        isReady: _areAnimationsDisabled,
        isWarningOnly: false,
        icon: Icons.speed_rounded,
        actionLabel: _areAnimationsDisabled ? 'ON' : 'OFF',
        isToggle: true,
        toggleValue: _areAnimationsDisabled,
        isToggleBusy: _isTogglingAnimations,
        onToggle: _toggleAnimations,
      ),
      _CheckupItem(
        title: 'OLA & Uber Hardware Touch (Wi-Fi ADB)',
        subtitle: isHardwareReady
            ? (_isTcpip5555
                ? (isTamil
                    ? 'Connected (Offline Ready • Port 5555)'
                    : 'Connected (Offline Ready • Port 5555)')
                : (isTamil
                    ? 'Connected (Wi-Fi Only • Keep Wi-Fi ON)'
                    : 'Connected (Wi-Fi Only • Keep Wi-Fi ON)'))
            : (isAdbRequiredAppEnabled
                ? (isTamil
                    ? '$enabledAdbAppsLabel ON ಆಗಿದೆ! ಸರಿಯಾಗಿ ಕಾರ್ಯನಿರ್ವಹಿಸಲು Wi-Fi ADB ಖಂಡಿತವಾಗಿ ಅಗತ್ಯವಿದೆ'
                    : '$enabledAdbAppsLabel is ON! Wi-Fi ADB is strictly required to work properly')
                : (isTamil
                    ? 'Rapido, Porter & Namma Yatri ಗೆ ಅಗತ್ಯವಿಲ್ಲ; OLA ಅಥವಾ Uber ಬಳಸಿದರೆ ಖಂಡಿತವಾಗಿ ಸಂಪರ್ಕಿಸಿ'
                    : 'Optional for Rapido, Porter & Namma Yatri; required when using OLA or Uber')),
        isReady: isHardwareReady || !isAdbRequiredAppEnabled,
        isWarningOnly: !isAdbRequiredAppEnabled,
        isOptionalOk: !isHardwareReady && !isAdbRequiredAppEnabled,
        icon: Icons.bolt_rounded,
        actionLabel: isTamil ? 'Setup' : 'Setup',
        onAction: _openAdbSetup,
      ),
    ];

    final allAttentionItems = [
      ...mandatoryItems.where((i) => !i.isReady),
      ...additionalItems.where((i) => !i.isReady && !i.isOptionalOk),
    ];

    final int totalChecks = mandatoryItems.length + (isAdbRequiredAppEnabled ? 3 : 2);
    final int passedChecks = mandatoryItems.where((i) => i.isReady).length +
        (_isNotificationGranted ? 1 : 0) +
        (_areAnimationsDisabled ? 1 : 0) +
        (isAdbRequiredAppEnabled ? (isHardwareReady ? 1 : 0) : 0);
    final int missingCount = allAttentionItems.length;
    final bool allReady = missingCount == 0;

    return Scaffold(
      backgroundColor: AppThemeColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppThemeColors.appBarBg,
        elevation: 0,
        systemOverlayStyle: isDarkMode ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppThemeColors.appBarTitle),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isTamil ? 'Setup Checkup (ಸಿದ್ಧತೆ ಸ್ಥಿತಿ)' : 'Setup Checkup',
          style: TextStyle(
            color: AppThemeColors.appBarTitle,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            tooltip: isTamil ? 'ನವೀಕರಿಸಿ' : 'Refresh',
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF00E5FF)),
            onPressed: _refreshStatus,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF00E5FF)))
          : RefreshIndicator(
              onRefresh: _refreshStatus,
              color: const Color(0xFF00E5FF),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildSummaryCard(allReady, missingCount, passedChecks, totalChecks),
                  const SizedBox(height: 18),
                  Text(
                    isTamil ? 'ಕಡ್ಡಾಯ ಸೆಟ್ಟಿಂಗ್‌ಗಳು (Required)' : 'Required Setup',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: AppThemeColors.textSecondary,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...mandatoryItems.map(_buildChecklistCard),
                  const SizedBox(height: 14),
                  Text(
                    isTamil ? 'ಹೆಚ್ಚುವರಿ & OLA / Uber ಸೆಟ್ಟಿಂಗ್‌ಗಳು' : 'Notifications & Hardware Touch (OLA / Uber)',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: AppThemeColors.textSecondary,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...additionalItems.map(_buildChecklistCard),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildSummaryCard(bool allReady, int missingCount, int passed, int total) {
    final Color accentColor = allReady ? const Color(0xFF00E676) : const Color(0xFFFF5252);
    final double progress = total > 0 ? (passed / total).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: allReady
              ? (isDarkMode
                  ? [const Color(0xFF07291A), const Color(0xFF0A1B2E)]
                  : [const Color(0xFFECFDF5), const Color(0xFFE0F2FE)])
              : (isDarkMode
                  ? [const Color(0xFF2B1015), const Color(0xFF121829)]
                  : [const Color(0xFFFEF2F2), const Color(0xFFFFF7ED)]),
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accentColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.16),
            blurRadius: 12,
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
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accentColor.withValues(alpha: 0.18),
                  border: Border.all(color: accentColor.withValues(alpha: 0.6)),
                ),
                child: Icon(
                  allReady ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                  color: accentColor,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      allReady
                          ? (isTamil ? 'ಎಲ್ಲವೂ ಸಿದ್ಧವಾಗಿದೆ! (Ready to Use)' : 'All Set! Ready to Use')
                          : (isTamil
                              ? '$missingCount ಸೆಟ್ಟಿಂಗ್‌ಗಳನ್ನು ಸರಿಪಡಿಸಬೇಕು'
                              : '$missingCount item${missingCount == 1 ? '' : 's'} need attention'),
                      style: TextStyle(
                        color: AppThemeColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      allReady
                          ? (isTamil
                              ? 'Auto Clicker ತಡೆಯಿಲ್ಲದೆ ಕಾರ್ಯನಿರ್ವಹಿಸಲು ಎಲ್ಲಾ ಸೆಟ್ಟಿಂಗ್‌ಗಳು ಸರಿಯಾಗಿವೆ.'
                              : 'Everything is properly configured for automatic ride acceptance.')
                          : (isTamil
                              ? 'ಕೆಳಗೆ ಕೆಂಪು ಬಣ್ಣದಲ್ಲಿರುವುದನ್ನು Fix ಮಾಡಿದರೆ ತಕ್ಷಣ ಕೆಲಸ ಮಾಡುತ್ತದೆ.'
                              : 'Tap the action button on any missing item below to fix it.'),
                      style: TextStyle(
                        color: AppThemeColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isTamil ? 'ಪ್ರಗತಿ' : 'Readiness Progress',
                style: TextStyle(
                  color: AppThemeColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '$passed / $total ${isTamil ? 'ಸಿದ್ಧ' : 'Ready'}',
                style: TextStyle(
                  color: accentColor,
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: isDarkMode ? Colors.white12 : Colors.black12,
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChecklistCard(_CheckupItem item) {
    final bool isOk = item.isReady;
    final Color statusColor = isOk
        ? (item.isOptionalOk ? const Color(0xFF38BDF8) : const Color(0xFF00E676))
        : (item.isWarningOnly ? const Color(0xFFFF9800) : const Color(0xFFFF5252));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppThemeColors.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: statusColor.withValues(alpha: isOk ? 0.35 : 0.75),
          width: isOk ? 1.0 : 1.4,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: statusColor.withValues(alpha: 0.14),
            ),
            child: Icon(
              isOk
                  ? (item.isOptionalOk ? Icons.info_outline_rounded : Icons.check_circle_rounded)
                  : Icons.error_outline_rounded,
              color: statusColor,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(item.icon, size: 14, color: AppThemeColors.textSecondary),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        item.title,
                        style: TextStyle(
                          color: AppThemeColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  item.subtitle,
                  style: TextStyle(
                    color: AppThemeColors.textSecondary,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (item.isToggle)
            item.isToggleBusy
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00E676)),
                    ),
                  )
                : Switch(
                    value: item.toggleValue,
                    onChanged: (val) => item.onToggle?.call(val),
                    activeThumbColor: Colors.white,
                    activeTrackColor: const Color(0xFF00E676),
                    inactiveThumbColor: isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    inactiveTrackColor: isDarkMode ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                  )
          else if (isOk && !item.isOptionalOk)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF00E676).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF00E676).withValues(alpha: 0.5)),
              ),
              child: Text(
                isTamil ? 'ಸರಿ' : 'Ready',
                style: const TextStyle(
                  color: Color(0xFF00E676),
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            )
          else
            ElevatedButton(
              onPressed: item.onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: item.isOptionalOk
                    ? (isDarkMode ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0))
                    : statusColor,
                foregroundColor: item.isOptionalOk ? AppThemeColors.textPrimary : Colors.black,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                item.actionLabel,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
              ),
            ),
        ],
      ),
    );
  }
}

class _CheckupItem {
  final String title;
  final String subtitle;
  final bool isReady;
  final bool isWarningOnly;
  final bool isOptionalOk;
  final IconData icon;
  final String actionLabel;
  final Future<void> Function()? onAction;
  final bool isToggle;
  final bool toggleValue;
  final bool isToggleBusy;
  final Future<void> Function(bool value)? onToggle;

  _CheckupItem({
    required this.title,
    required this.subtitle,
    required this.isReady,
    required this.isWarningOnly,
    this.isOptionalOk = false,
    required this.icon,
    required this.actionLabel,
    this.onAction,
    this.isToggle = false,
    this.toggleValue = false,
    this.isToggleBusy = false,
    this.onToggle,
  });
}
