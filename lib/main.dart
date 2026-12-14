import 'dart:async';

import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

import 'package:http/http.dart' as http;

import 'package:package_info_plus/package_info_plus.dart';

import 'package:android_id/android_id.dart'; // 🔒 Device Binding
import 'widgets/app_update_dialog.dart';
import 'payment_page.dart';



import 'login_page.dart';

import 'profile_page.dart';
import 'location_profiles_page.dart';
import 'adb_setup_page.dart';
import 'setup_checkup_page.dart';

import 'package:socket_io_client/socket_io_client.dart' as IO;

import 'package:shared_preferences/shared_preferences.dart';




bool isTamil = false;
bool isDarkMode = true;
final ValueNotifier<bool> isDarkModeNotifier = ValueNotifier<bool>(true);
final ValueNotifier<Map<String, dynamic>?> adbAutoSetupUpdateNotifier = ValueNotifier<Map<String, dynamic>?>(null);

// ─────────────────────────────────────────────────────────────────────────────
// Unified Dynamic App Theme Colors (Guarantees Perfect Contrast in Both Modes)
// ─────────────────────────────────────────────────────────────────────────────
class AppThemeColors {
  static bool get isDark => isDarkMode;

  // Scaffold & App Bar
  static Color get scaffoldBg => isDark ? const Color(0xFF070D18) : const Color(0xFFF0F4F8);
  static Color get appBarBg => isDark ? const Color(0xFF070D18) : Colors.white;
  static Color get appBarTitle => isDark ? Colors.white : const Color(0xFF111827);

  // Cards & Containers
  static Color get cardBg => isDark ? const Color(0xFF0B1426) : Colors.white;
  static Color get cardInnerBg => isDark ? const Color(0xFF0F1B33) : const Color(0xFFF8FAFC);
  static Color get cardBorder => isDark ? const Color(0xFF1E355B) : const Color(0xFFE2E4E8);

  // Selectors (Language / Theme buttons)
  static Color get selectorBg => isDark ? const Color(0xFF0C172C) : const Color(0xFFEDF0F3);
  static Color get selectorBorder => isDark ? const Color(0xFF00E5FF).withOpacity(0.3) : const Color(0xFFD1D5DB);
  static Color get selectorUnselectedText => isDark ? const Color(0xFF38BDF8) : const Color(0xFF1E293B);

  // Typography
  static Color get textPrimary => isDark ? Colors.white : const Color(0xFF111827);
  static Color get textSecondary => isDark ? const Color(0xFF8FA0B8) : const Color(0xFF64748B);
  static Color get textMuted => isDark ? const Color(0xFF5A6E85) : const Color(0xFF94A3B8);

  // Badges
  static Color get activeBadgeBg => isDark ? const Color(0xFF00E5FF).withOpacity(0.15) : const Color(0xFFE0F7FA);
  static Color get inactiveBadgeBg => isDark ? const Color(0xFF142442) : const Color(0xFFF1F3F5);

  // Dialogs
  static Color get dialogBg => isDark ? const Color(0xFF0C172C) : Colors.white;
}



final Map<String, String> _ta = {

  'Dark Mode': 'ಡಾರ್ಕ್ ಮೋಡ್',
  'Light Mode': 'ಲೈಟ್ ಮೋಡ್',
  'Sikkithu': 'Sikkithu',
  'Azhai Sikkithu': 'Sikkithu',

  'Open Profile': 'ಪ್ರೊಫೈಲ್',

  'Ride Accept Automation': 'ಸ್ವಯಂ ರೈಡ್ ಸ್ವೀಕಾರ',

  'Active': 'ಸಕ್ರಿಯ',

  'Show Floating Icon': 'ತೇಲುವ ಐಕಾನ್ ತೋರಿಸಿ',

  'Display status over other apps': 'ಇತರ ಆ್ಯಪ್‌ಗಳ ಮೇಲೂ ಸ್ಥಿತಿ ತೋರಿಸಿ',

  'Location Profiles': 'ಲೊಕೇಶನ್ ಪ್ರೊಫೈಲ್ಸ್',
  'Manage Profiles': 'ನಿರ್ವಹಿಸಿ',
  'Active Profiles': 'ಸಕ್ರಿಯ ಪ್ರೊಫೈಲ್‌ಗಳು',
  'No Location Profile Active': 'ಯಾವುದೇ ಲೊಕೇಶನ್ ಪ್ರೊಫೈಲ್ ಸಕ್ರಿಯವಾಗಿಲ್ಲ',
  'Tap to manage profiles or use Smart Fare': 'Profiles ಟ್ಯಾಪ್ ಮಾಡಿ ಅಥವಾ Smart Fare ಬಳಸಿ',
  'Confirm & Start': 'ದೃಢೀಕರಿಸಿ ಮತ್ತು ಪ್ರಾರಂಭಿಸಿ',
  'Cancel': 'ರದ್ದುಮಾಡಿ',


  'No profiles added. Add a profile for predefined locations.': 'ಇನ್ನೂ ಯಾವುದೇ ಪ್ರೊಫೈಲ್ ಸೇರಿಸಲಾಗಿಲ್ಲ. ಮೇಲೆ ಹೊಸ ಪ್ರೊಫೈಲ್ ಸೇರಿಸಿ.',

  'Accepted': 'ಸ್ವೀಕರಿಸಿದವು',

  'Skipped': 'ಬಿಟ್ಟವು',

  'Earnings': 'ಗಳಿಕೆ',

  'Status': 'ಸ್ಥಿತಿ',

  'Open Ride History Page': 'ರೈಡ್ ಇತಿಹಾಸ ತೆರೆಯಿರಿ',

  'Apps': 'ಆ್ಯಪ್‌ಗಳು',

  'Enable Auto Click': 'ಆಟೋ ಕ್ಲಿಕ್ಕರ್ ಆನ್ ಮಾಡಿ',

  'Pickup Distance': 'ಪಿಕಪ್ ದೂರ',

  'Drop Distance': 'ಡ್ರಾಪ್ ದೂರ',

  'Price Range': 'ಬೆಲೆ ಶ್ರೇಣಿ',

  'Set Crop Box': 'ಕ್ರಾಪ್ ಬಾಕ್ಸ್ (Crop Box) ಸೆಟ್ ಮಾಡಿ',

  'Save Filters': 'ಉಳಿಸಿ',

  'How It Works': 'ಇದು ಹೇಗೆ ಕೆಲಸ ಮಾಡುತ್ತದೆ?',

  'First enable Accessibility Service!': 'ಮೊದಲು Accessibility Service ಅನ್ನು ಆನ್ ಮಾಡಿ!',

  'Enable Accessibility Service': 'Accessibility Service ಅನ್ನು ಆನ್ ಮಾಡಿ',

  'Required to auto-click Accept buttons': 'Accept ಬಟನ್ ಅನ್ನು ಸ್ವಯಂಚಾಲಿತವಾಗಿ ಕ್ಲಿಕ್ ಮಾಡಲು ಇದು ಅಗತ್ಯವಿದೆ',

  'GO TO SETTINGS': 'ಸೆಟ್ಟಿಂಗ್ಸ್‌ಗೆ ಹೋಗಿ',

  'Ride History': 'ರೈಡ್ ಇತಿಹಾಸ',

  'Valid Data': 'ಸರಿಯಾದ ಡೇಟಾ',

  'All': 'ಎಲ್ಲಾ',

};



String t(String text) {

  if (isTamil && _ta.containsKey(text)) {

    return _ta[text]!;

  }

  return text;

}



String gAppVersion = '1.0.3';



void main() async {

  WidgetsFlutterBinding.ensureInitialized();

  try {

    final info = await PackageInfo.fromPlatform();

    gAppVersion = info.version;

  } catch (_) {}

  final prefs = await SharedPreferences.getInstance();

  isTamil = prefs.getBool('isTamil') ?? false;
  isDarkMode = prefs.getBool('isDarkMode') ?? true;
  isDarkModeNotifier.value = isDarkMode;

  final bool isLoggedIn = prefs.getString('driverId') != null;

  runApp(SikkithuApp(home: isLoggedIn ? const HomePage() : const LoginPage()));

}





// ─────────────────────────────────────────────────────────────────────────────

// App Root

// ─────────────────────────────────────────────────────────────────────────────

class SikkithuApp extends StatelessWidget {
  final Widget home;
  const SikkithuApp({super.key, required this.home});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: isDarkModeNotifier,
      builder: (context, isDark, child) {
        return MaterialApp(
          title: 'Sikkithu',
          debugShowCheckedModeBanner: false,
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            brightness: Brightness.light,
            colorScheme: const ColorScheme.light(
              primary: Color(0xFFFFCC00),
              onPrimary: Colors.black,
              surface: Colors.white,
              onSurface: Color(0xFF111827),
            ),
            scaffoldBackgroundColor: const Color(0xFFF6F7F9),
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              foregroundColor: Color(0xFF111827),
              elevation: 0.5,
            ),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF00E5FF),
              onPrimary: Color(0xFF070D18),
              surface: Color(0xFF0B1426),
              onSurface: Colors.white,
            ),
            scaffoldBackgroundColor: const Color(0xFF070D18),
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFF070D18),
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            useMaterial3: true,
          ),
          home: home,
        );
      },
    );
  }
}



// ─────────────────────────────────────────────────────────────────────────────

// App Info Model

// ─────────────────────────────────────────────────────────────────────────────

class AppInfo {

  final String id;

  final String name;

  final String emoji;

  final Color primaryColor;

  final Color cardColor;

  final String acceptButtonName;

  final bool isAvailable;



  const AppInfo({

    required this.id,

    required this.name,

    required this.emoji,

    required this.primaryColor,

    required this.cardColor,

    required this.acceptButtonName,

    this.isAvailable = true,

  });

}



const List<AppInfo> kApps = [

  AppInfo(

    id: 'rapido',

    name: 'Rapido',

    emoji: '🛺',

    primaryColor: Color(0xFFFFCC00),

    cardColor: Color(0xFF2A2200),

    acceptButtonName: '"Accept" button',

  ),

  AppInfo(

    id: 'uber',

    name: 'Uber',

    emoji: '⬛',

    primaryColor: Color(0xFFFFFFFF),

    cardColor: Color(0xFF1A1A1A),

    acceptButtonName: '"Match" button',

    isAvailable: true,

  ),

  AppInfo(
    id: 'ola',
    name: 'OLA',
    emoji: '🟡',
    primaryColor: Color(0xFFF7C31C),
    cardColor: Color(0xFF2A1F00),
    acceptButtonName: '"Accept in X" button',
  ),
  AppInfo(
    id: 'porter',
    name: 'Porter',
    emoji: '🚚',
    primaryColor: Color(0xFF2962FF),
    cardColor: Color(0xFF0A1B3D),
    acceptButtonName: '"Accept in Xs" slider',
  ),
  AppInfo(
    id: 'nammayatri',
    name: 'Namma Yatri',
    emoji: '🛺',
    primaryColor: Color(0xFF16A34A),
    cardColor: Color(0xFF0A2616),
    acceptButtonName: '"Accept" button',
  ),
  AppInfo(
    id: 'zomato',
    name: 'Zomato',
    emoji: '🛵',
    primaryColor: Color(0xFFE23744),
    cardColor: Color(0xFF250D10),
    acceptButtonName: '"Swipe to accept" slider',
  ),
];



// LocationProfile model is imported from location_profiles_page.dart

const _channel = MethodChannel('com.sikkithu.app/core');



// ─────────────────────────────────────────────────────────────────────────────

// Home Page

// ─────────────────────────────────────────────────────────────────────────────

class HomePage extends StatefulWidget {

  const HomePage({super.key});



  @override

  State<HomePage> createState() => _HomePageState();

}



class _HomePageState extends State<HomePage> with WidgetsBindingObserver {

  Future<void> _requestNotificationPermission() async {
    try {
      await _channel.invokeMethod('requestNotificationPermission');
    } catch (e) {
      debugPrint('[Notification] Permission error: $e');
    }
  }

  Future<void> _showAppNotification(String title, String message, {int id = 1002}) async {

    try {

      await _channel.invokeMethod('showNotification', {

        'title': title,

        'message': message,

        'id': id,

      });

    } catch (e) {

      debugPrint('[Notification] Error: $e');

    }

  }



  Future<void> _scheduleBlockEndNotification(int triggerAtMillis) async {

    try {

      await _channel.invokeMethod('scheduleBlockEndNotification', {

        'triggerAtMillis': triggerAtMillis,

        'title': isTamil ? 'Sikkithu - 12 ಗಂಟೆಗಳ ನಿರ್ಬಂಧ ಮುಗಿದಿದೆ!' : 'Sikkithu - 12hr Block Ended',

        'message': isTamil

            ? 'ನಿಮ್ಮ ನಿರ್ಬಂಧವನ್ನು ತೆಗೆದುಹಾಕಲಾಗಿದೆ! ಈಗ ನೀವು ಆ್ಯಪ್ ಅನ್ನು ಬಳಸಬಹುದು.'

            : 'Your block is removed and you can use the app now.',

      });

    } catch (e) {

      debugPrint('[Notification] Schedule error: $e');

    }

  }



  Future<void> _cancelBlockEndNotification() async {

    try {

      await _channel.invokeMethod('cancelBlockEndNotification');

    } catch (e) {

      debugPrint('[Notification] Cancel error: $e');

    }

  }



  String? _driverId;

  String? _deviceId;

  IO.Socket? _socket;

  bool _serviceActive = false;

  bool _isHUDEnabled = true;

  bool _autoDeclineEnabled = false;

  int _currentNavIndex = 0;
  final GlobalKey<_RideHistoryPageState> _rideHistoryKey = GlobalKey<_RideHistoryPageState>();
  final ScrollController _homeScrollController = ScrollController();
  final ScrollController _settingsScrollController = ScrollController();
  bool _isResumingRefresh = false;
  DateTime? _lastResumeRefreshAt;

  void _switchToTab(int index) {
    setState(() => _currentNavIndex = index);
    if (index == 1) {
      _rideHistoryKey.currentState?.refreshHistory();
    }
  }

  bool _avoidDropEnabled = false;
  List<String> _avoidDropLocations = [];
  final TextEditingController _avoidDropController = TextEditingController();

  static const bool _showDisconnectAdbButton = false;
  bool _isAdbConnected = false;
  int _adbConnectPort = -1;
  bool _isTcpip5555 = false;
  bool _olaDevBypassEnabled = false;
  bool _isDevOptionsActive = false;
  bool _hasSecureSettingsPermission = false;

  bool _isFreeByAdmin = false;
  String _subscriptionPlan = 'none';
  int _expiryTimestampMs = 0;
  int _serverTimeOffsetMs = 0;
  bool _isSubscriptionLoaded = false;
  Timer? _subscriptionCountdownTimer;
  int _remainingSeconds = 0;

  int get _currentServerNowMs => DateTime.now().millisecondsSinceEpoch + _serverTimeOffsetMs;
  bool get _isFreeTrialActive => !_isFreeByAdmin && _subscriptionPlan == 'trial' && _expiryTimestampMs > _currentServerNowMs;
  bool get _isPaidSubscriptionActive => !_isFreeByAdmin && _subscriptionPlan != 'trial' && _expiryTimestampMs > _currentServerNowMs;
  bool get _hasActiveAccess => _isFreeByAdmin || (_expiryTimestampMs > _currentServerNowMs);

  int _totalAccepted = 0;

  int _totalSkipped = 0;

  double _totalEarnings = 0.0;

  String _lastActivity = 'Waiting for ride requests...';
  Map<String, dynamic>? _lastRideDetails;

  bool _isDailyLimitActive = false;

  int _dailyLimitEndTime = 0;

  int _dailyTripCount = 0;

  double _dailyEarnings = 0.0;

  Timer? _dailyLimitCountdownTimer;

  String _currentAppVersion = gAppVersion;

  bool _isDailyLimitDialogShowing = false;

  bool _isAdRequired = false;

  double _adHoursRemaining = 0.0;

  bool _isAdDialogShowing = false;



  // Per-app state

  final Map<String, bool> _appEnabled = {};

  final Map<String, RangeValues> _pickupRanges = {};

  final Map<String, RangeValues> _dropRanges = {};

  final Map<String, RangeValues> _priceRanges = {};

  // Unified Global Ride Filters (Applies to all ride apps: Rapido, Ola, Uber)
  RangeValues _globalPickupRange = const RangeValues(0.0, 5.0);
  RangeValues _globalDropRange = const RangeValues(0.0, 50.0);
  RangeValues _globalPriceRange = const RangeValues(0.0, 1500.0);
  bool _hasUnsavedGlobalFilters = false;

  // Smart Fare Mode — per-app toggle (new feature)

  // When ON: accepts based on KM + Price only — no location name check needed

  final Map<String, bool> _smartFareModeEnabled = {};



  // Location Profiles

  List<LocationProfile> _profiles = [];
  final Map<String, bool> _hasUnsavedFilters = {};

  // Rapido Custom Click Speed / Delay: 0ms, 1ms, 10ms, or 50ms (default: 50ms)
  int _rapidoClickDelay = 50;

  // Setup Checkup live status summary
  int _setupMissingCount = 0;
  bool _isSetupCheckupLoaded = false;
  final GlobalKey _appsSectionKey = GlobalKey();
  final GlobalKey _globalFilterCardKey = GlobalKey();



  @override

  void initState() {

    super.initState();

    _initDriverId();

    _syncDeviceSilently(); // 🔒 Device Binding: Home Screen silent sync

    WidgetsBinding.instance.addObserver(this);

    for (final app in kApps) {

      _appEnabled[app.id] = false;

      _pickupRanges[app.id] = const RangeValues(0.0, 5.0);

      _dropRanges[app.id] = const RangeValues(0.0, 50.0);

      _priceRanges[app.id] = const RangeValues(0.0, 1500.0);

      _smartFareModeEnabled[app.id] = false;

    }

    _loadAllStates();

    _setupMethodCallHandler();

    _checkAdbStatus();
    _checkOlaDevBypassStatus();
    _checkSetupSummary();

    _loadAppVersion();

    _requestNotificationPermission();

  }



  Future<void> _initDriverId() async {
    final prefs = await SharedPreferences.getInstance();
    final cachedFree = prefs.getBool('isFreeByAdmin') ?? false;
    final cachedPlan = prefs.getString('subscriptionPlan') ?? 'none';
    final cachedExpiryMs = prefs.getInt('expiryTimestampMs') ?? 0;
    final cachedOffsetMs = prefs.getInt('serverTimeOffsetMs') ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch + cachedOffsetMs;
    final hasCachedSubState =
        prefs.containsKey('subscriptionPlan') ||
        prefs.containsKey('expiryTimestampMs') ||
        prefs.containsKey('isFreeByAdmin');

    setState(() {
      _driverId = prefs.getString('driverId');
      _deviceId = prefs.getString('deviceId');
      if (hasCachedSubState) {
        _isFreeByAdmin = cachedFree;
        _subscriptionPlan = cachedPlan;
        _expiryTimestampMs = cachedExpiryMs;
        _serverTimeOffsetMs = cachedOffsetMs;
        _isSubscriptionLoaded = true;
        _remainingSeconds = (!cachedFree && cachedExpiryMs > nowMs)
            ? ((cachedExpiryMs - nowMs) / 1000).ceil().clamp(0, 99999999)
            : 0;
      }
    });

    if (hasCachedSubState) {
      _syncSubscriptionToNative();
      _startSubscriptionCountdownTimer();
    }

    _initSocketAndDriver();
    _checkAdStatus();
    _fetchAcceptedTripsFromDB();
  }

  // 🔒 Device Binding: Home Screen-ல் உள்ள பழைய users-க்கு silent sync
  // FORCE_LOGOUT வந்தால் மட்டுமே logout செய்யும் — network error இருந்தாலும் user-ஐ kick out செய்யாது
  Future<void> _syncDeviceSilently() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final phone = prefs.getString('driverPhone') ?? prefs.getString('driverId') ?? '';
      if (phone.isEmpty) return;

      // ANDROID_ID எடு
      String deviceId = '';
      try {
        const androidIdPlugin = AndroidId();
        final id = await androidIdPlugin.getId();
        deviceId = id ?? prefs.getString('deviceId') ?? '';
      } catch (_) {
        deviceId = prefs.getString('deviceId') ?? '';
      }
      if (deviceId.isEmpty) return;

      final response = await http.post(
        Uri.parse('http://43.205.135.3:3000/api/sikkithu/sync-device'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'phone': phone, 'device_id': deviceId}),
      ).timeout(const Duration(seconds: 12));

      final data = jsonDecode(response.body);

      if (data['action'] == 'FORCE_LOGOUT') {
        await prefs.clear();
        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const LoginPage()),
            (route) => false,
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                data['message']?.toString() ??
                    'ಬೇರೆ ಸಾಧನದಲ್ಲಿ Login ಆಗಿದೆ. ದಯವಿಟ್ಟು ಮತ್ತೆ Login ಮಾಡಿ.',
              ),
              backgroundColor: Colors.redAccent,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
      // 200 OK / action:'OK' → எதுவும் செய்ய வேண்டாம்
    } catch (e) {
      // Network error → silent fail — user-ஐ தொந்தரவு செய்ய வேண்டாம்
      debugPrint('[SyncDevice] Silent fail (network error): $e');
    }
  }

  void _initSocketAndDriver() {

    if (_driverId == null) return;

    _socket = IO.io('http://43.205.135.3:3000/sikkithu', <String, dynamic>{

      'transports': ['websocket'],

      'autoConnect': true,

      'query': {'driver_id': _driverId},

    });



    _socket?.onConnect((_) {

      debugPrint('Connected to socket server');

      if (_driverId != null) {

        _socket?.emit('identifySikkithu', {

          'driverId': _driverId,

          'appVersion': _currentAppVersion,

        });

      }

    });



    _socket?.on('subscriptionUpdated', (data) {
      if (mounted && data is Map) {
        _applySubscriptionPayload(Map<String, dynamic>.from(data));
      }
    });

    _socket?.on('clickerBlockStatus', (data) {

      if (data['isBlocked'] == true) {

        _fetchAcceptedTripsFromDB();

      }

    });



    _socket?.on('forceLogout', (data) {

      _handleLogout(data['message'] ?? 'Logged in from another device.');

    });



    _socket?.on('dailyLimitReached', (data) {

      if (mounted) {

        final endTime = data['endTime'] as int? ?? 0;

        final trips = data['dailyTrips'] as int? ?? 0;

        final earnings = (data['dailyEarnings'] as num?)?.toDouble() ?? 0.0;

        _handleDailyLimitTriggered(endTime, trips, earnings);

      }

    });



    _socket?.on('forceAppUpdate', (data) {

      if (mounted) {

        final ver = data['version'] as String? ?? 'Latest';

        final url = data['apkUrl'] as String? ?? '';

        _showForceUpdateDialog(ver, url);

      }

    });



    _socket?.on('adWatchCompleted', (data) {

      if (mounted) {

        _handleAdComplete();

      }

    });



    _socket?.on('dailyLimitRemoved', (data) {

      if (mounted) {

        _dailyLimitCountdownTimer?.cancel();

        _cancelBlockEndNotification();

        setState(() {

          _isDailyLimitActive = false;

          _dailyLimitEndTime = 0;

        });

        if (_isDailyLimitDialogShowing) {

          Navigator.of(context, rootNavigator: true).pop();

          _isDailyLimitDialogShowing = false;

        }

        final msg = (data != null && data['message'] != null)

            ? data['message'].toString()

            : (isTamil

                ? 'ಅಡ್ಮಿನ್ ನಿಮ್ಮ 12 ಗಂಟೆಗಳ ನಿರ್ಬಂಧವನ್ನು ತೆಗೆದುಹಾಕಿದ್ದಾರೆ! ಈಗ ಆ್ಯಪ್‌ಗಳನ್ನು ಬಳಸಬಹುದು.'

                : 'Your block is removed and you can use the app.');



        _showAppNotification(

          isTamil ? 'Sikkithu - ನಿರ್ಬಂಧ ತೆಗೆಯಲಾಗಿದೆ!' : 'Sikkithu - Block Removed',

          msg,

          id: 1006,

        );



        ScaffoldMessenger.of(context).showSnackBar(

          SnackBar(

            content: Text(msg),

            backgroundColor: Colors.green,

            duration: const Duration(seconds: 4),

          ),

        );

      }

    });

  }



  // ─── AD System (6-hour access & cross-app reward) ─────────────────────────



  Future<void> _checkAdStatus() async {
    if (mounted && _isAdRequired) {
      setState(() {
        _isAdRequired = false;
        _adHoursRemaining = 0.0;
      });
    }
  }



  void _disableAllApps() {

    for (final app in kApps) {

      if (_appEnabled[app.id] == true) {

        _setAppEnabled(app.id, false);

      }

    }

  }



  void _showWatchAdDialog(double hoursRemaining) {
    return;
  }





  void _handleAdComplete() {

    if (!mounted) return;

    setState(() {

      _isAdRequired = false;

      _adHoursRemaining = 6.0;

    });



    if (_isAdDialogShowing) {

      Navigator.of(context, rootNavigator: true).pop();

      _isAdDialogShowing = false;

    }



    _showAppNotification(

      isTamil ? 'Sikkithu - ಬಹುಮಾನ ಸಿಕ್ಕಿದೆ! 🎬' : 'Sikkithu - Reward Unlocked! 🎬',

      isTamil

          ? 'ಜಾಹೀರಾತು ನೋಡಿದ್ದಕ್ಕೆ ಧನ್ಯವಾದಗಳು! ಈಗ 6 ಗಂಟೆಗಳ ಪಾಸ್ ಸಿಕ್ಕಿದೆ. ಆ್ಯಪ್ ಬಳಕೆಗೆ ಸಿದ್ಧವಾಗಿದೆ.'

          : 'Now you get reward! Now you can use the app (6 hours access).',

      id: 1007,

    );



    ScaffoldMessenger.of(context).showSnackBar(

      SnackBar(

        content: Text(

          isTamil

              ? '✅ ಜಾಹೀರಾತು ಮುಗಿದಿದೆ! ಈಗ Sikkithu ಬಳಸಬಹುದು.'

              : '✅ Ad watched! Now you can use the app (6 hrs access).',

        ),

        backgroundColor: const Color(0xFF00C853),

        duration: const Duration(seconds: 4),

      ),

    );

  }



  void _handleLogout(String message) async {

    for (final app in kApps) {

      if (_appEnabled[app.id] == true) {

        _setAppEnabled(app.id, false);

      }

    }

    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('isLoggedIn', false);

    await prefs.remove('driverId');

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.red));

    Navigator.pushAndRemoveUntil(

      context,

      MaterialPageRoute(builder: (context) => const LoginPage()),

      (route) => false,

    );

  }



  @override
  void dispose() {
    _homeScrollController.dispose();
    _settingsScrollController.dispose();
    _avoidDropController.dispose();
    _dailyLimitCountdownTimer?.cancel();
    _subscriptionCountdownTimer?.cancel();
    _socket?.disconnect();
    _socket?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      FocusManager.instance.primaryFocus?.unfocus();
      final now = DateTime.now();
      if (_isResumingRefresh ||
          (_lastResumeRefreshAt != null &&
              now.difference(_lastResumeRefreshAt!) < const Duration(milliseconds: 350))) {
        return;
      }
      _isResumingRefresh = true;
      _lastResumeRefreshAt = now;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) {
          _isResumingRefresh = false;
          return;
        }
        try {
          await Future.wait([
            _checkServiceStatus(),
            _checkAdbStatus(),
            _fetchAcceptedTripsFromDB(),
            _checkSetupSummary(),
          ]);
        } finally {
          _isResumingRefresh = false;
        }
      });
    }
  }



  // ── Method Channel Handler (receive from native) ──────────────────────────



  void _setupMethodCallHandler() {

    _channel.setMethodCallHandler((call) async {

      if (call.method == 'onRideEvent') {
        final raw = call.arguments as Map? ?? {};
        final data = Map<String, dynamic>.from(raw);
        setState(() {
          _lastRideDetails = data;
          final status = (data['status'] ?? '').toString();
          final app = data['appName'] ?? '';
          final loc = data['dropLocation'] ?? data['location'] ?? '';
          final fare = (data['fare'] as num?)?.toDouble() ?? 0.0;
          final fareStr = fare > 0 ? ' • ₹${fare.toStringAsFixed(0)}' : '';

          if (status == 'ACCEPTED') {
            _lastActivity = '✅ [$app] Accepted → $loc$fareStr';
          } else if (status == 'SKIPPED') {
            _lastActivity = '❌ [$app] Skipped → $loc$fareStr';
          } else if (status == 'DETECTED') {
            _lastActivity = '⏳ [$app] Incoming → $loc$fareStr';
          }
        });
      } else if (call.method == 'onRideAccepted') {

        final appName = call.arguments['appName'] as String? ?? '';

        final location = call.arguments['location'] as String? ?? '';

        final double fare = (call.arguments['fare'] as num?)?.toDouble() ?? 0.0;

        setState(() {

          _totalAccepted++;

          _lastActivity = '✅ [$appName] Accepted → $location';

        });



        // Notify backend about the accepted trip

        if (_driverId != null) {

          http.post(

            Uri.parse('http://43.205.135.3:3000/api/sikkithu/update-trip'),

            headers: {'Content-Type': 'application/json'},

            body: jsonEncode({

              'driver_id': _driverId,

              'fare': fare,

              'app_version': _currentAppVersion,

            }),

          ).then((response) {

            if (response.statusCode == 200) {

              final data = jsonDecode(response.body);

              final bool dailyActive = data['daily_limit_active'] ?? false;

              final int dailyEnd = data['daily_limit_end_time'] ?? 0;

              final int dailyTrips = data['daily_trip_count'] ?? 0;

              final double dailyEarn = (data['daily_earnings'] as num?)?.toDouble() ?? 0.0;



              setState(() {

                _dailyTripCount = dailyTrips;
                _dailyEarnings = dailyEarn;

              });



              if (dailyActive && dailyEnd > DateTime.now().millisecondsSinceEpoch) {

                _handleDailyLimitTriggered(dailyEnd, dailyTrips, dailyEarn);

              }

            }

          }).catchError((e) {

            debugPrint('Failed to update trip count to backend: $e');

          });

        }

      } else if (call.method == 'onRideSkipped') {
        final appName = call.arguments['appName'] as String? ?? '';
        final location = call.arguments['location'] as String? ?? '';
        setState(() {
          _totalSkipped++;
          _lastActivity = '❌ [$appName] Skipped → $location';
        });
      } else if (call.method == 'onRideDetected') {

        final appName = call.arguments['appName'] as String? ?? '';

        final info = call.arguments['info'] as String? ?? '';

        setState(() => _lastActivity = '⏳ [$appName] $info');

      } else if (call.method == 'onAdbAutoSetupUpdate') {
        final raw = call.arguments as Map? ?? {};
        adbAutoSetupUpdateNotifier.value = Map<String, dynamic>.from(raw);
      }

    });

  }



  // ── Load / Save ───────────────────────────────────────────────────────────



  Future<void> _loadAllStates() async {

    await _checkServiceStatus();

    try {

      final result = await _channel.invokeMethod<Map>('getAllAppStates');

      if (result != null && mounted) {

        setState(() {
          // Load Global Ride Filters
          double gPickupMin = (result['global_pickup_min'] as num?)?.toDouble() ?? (result['rapido_pickup_min'] as num?)?.toDouble() ?? 0.0;
          double gPickupMax = (result['global_pickup_max'] as num?)?.toDouble() ?? (result['rapido_pickup_max'] as num?)?.toDouble() ?? 5.0;
          if (gPickupMax > 5.0) gPickupMax = 5.0;
          _globalPickupRange = RangeValues(gPickupMin, gPickupMax);

          double gDropMin = (result['global_drop_min'] as num?)?.toDouble() ?? (result['rapido_drop_min'] as num?)?.toDouble() ?? 0.0;
          double gDropMax = (result['global_drop_max'] as num?)?.toDouble() ?? (result['rapido_drop_max'] as num?)?.toDouble() ?? 50.0;
          if (gDropMax > 100.0) gDropMax = 100.0;
          _globalDropRange = RangeValues(gDropMin, gDropMax);

          double gPriceMin = (result['global_price_min'] as num?)?.toDouble() ?? (result['rapido_price_min'] as num?)?.toDouble() ?? 0.0;
          double gPriceMax = (result['global_price_max'] as num?)?.toDouble() ?? (result['rapido_price_max'] as num?)?.toDouble() ?? 1500.0;
          if (gPriceMax > 2000.0) gPriceMax = 2000.0;
          _globalPriceRange = RangeValues(gPriceMin, gPriceMax);

          for (final app in kApps) {
            _appEnabled[app.id] = result['${app.id}_enabled'] as bool? ?? false;
            _pickupRanges[app.id] = _globalPickupRange;
            _dropRanges[app.id] = _globalDropRange;
            _priceRanges[app.id] = _globalPriceRange;
          }

          _totalAccepted = result['totalAccepted'] as int? ?? 0;

            _totalSkipped = result['totalSkipped'] as int? ?? 0;

            _totalEarnings = (result['totalEarnings'] as num?)?.toDouble() ?? 0.0;

          _isHUDEnabled = result['isHUDEnabled'] as bool? ?? true;

          _autoDeclineEnabled = result['auto_decline_enabled'] as bool? ?? false;

          _hasSecureSettingsPermission = result['hasSecureSettings'] == true;
          _isAdbConnected = result['isAdbConnected'] == true;
          _isTcpip5555 = result['isTcpip5555'] == true;
          _olaDevBypassEnabled = result['ola_dev_bypass_enabled'] == true;

          _avoidDropEnabled = result['avoid_drop_enabled'] as bool? ?? false;
          final rawAvoidJson = result['avoid_drop_locations'] as String? ?? '[]';
          try {
            final List decodedAvoid = jsonDecode(rawAvoidJson);
            _avoidDropLocations = decodedAvoid
                .map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList();
          } catch (_) {
            _avoidDropLocations = [];
          }
          final anySmartFareOn = _smartFareModeEnabled.values.any((v) => v);
          if (!anySmartFareOn && _avoidDropEnabled) {
            _avoidDropEnabled = false;
            _saveAvoidDropSettings();
          }

          for (final app in kApps) {

            _smartFareModeEnabled[app.id] = result['${app.id}_smartFareMode'] as bool? ?? false;

          }

          _rapidoClickDelay = (result['rapido_click_delay'] as num?)?.toInt() ?? 50;



          final profilesJson = result['locationProfiles'] as String? ?? '[]';

          try {

            final List decoded = jsonDecode(profilesJson);

            _profiles = decoded.map((e) => LocationProfile.fromJson(e)).toList();

          } catch (_) {

            _profiles = [];

            }

          final historyJson = result['ride_history'] as String? ?? '[]';
          try {
            final List hList = jsonDecode(historyJson);
            if (hList.isNotEmpty) {
              _lastRideDetails = Map<String, dynamic>.from(hList.last);
              final r = _lastRideDetails!;
              final status = r['status'] ?? '';
              final app = r['appName'] ?? '';
              final loc = r['dropLocation'] ?? r['location'] ?? '';
              final fare = (r['fare'] as num?)?.toDouble() ?? 0.0;
              final fareStr = fare > 0 ? ' • ₹${fare.toStringAsFixed(0)}' : '';
              if (status == 'ACCEPTED') {
                _lastActivity = '✅ [$app] Accepted → $loc$fareStr';
              } else if (status == 'SKIPPED') {
                _lastActivity = '❌ [$app] Skipped → $loc$fareStr';
              }
            }
          } catch (_) {}

          });

          _fetchAcceptedTripsFromDB();
          _checkAdbStatus();
          _checkSetupSummary();

        }

    } catch (_) {}

  }





  Future<void> _fetchAcceptedTripsFromDB() async {

    if (_driverId == null) return;

    if (_currentAppVersion == '1.0.0' && gAppVersion != '1.0.0') {

      _currentAppVersion = gAppVersion;

    }

    if (_deviceId == null || _deviceId!.isEmpty) {

      final prefs = await SharedPreferences.getInstance();

      _deviceId = prefs.getString('deviceId') ?? '';

    }

    try {

      final response = await http.post(

        Uri.parse('http://43.205.135.3:3000/api/sikkithu/profile'),

        headers: {'Content-Type': 'application/json'},

        body: jsonEncode({

          'driver_id': _driverId,

          'device_id': _deviceId ?? '',

          'app_version': _currentAppVersion,

        }),

      );

      if (response.statusCode == 200) {

        final data = jsonDecode(response.body);

        if (data['status'] == 'update_required') {
          _disableAllApps();
          final latestVer = (data['latestVersion'] ?? '').toString();
          final apkUrl = (data['apkUrl'] ?? '').toString();
          _showForceUpdateDialog(latestVer, apkUrl);
          return;
        }

        if (data['status'] == 'logout') {
          final msg = (data['message'] ?? '').toString();
          if (msg.toLowerCase().contains('update') || msg.toLowerCase().contains('outdated')) {
            _disableAllApps();
            final latestVer = (data['latestVersion'] ?? '').toString();
            final apkUrl = (data['apkUrl'] ?? '').toString();
            _showForceUpdateDialog(latestVer, apkUrl);
            return;
          }
          _handleLogout(msg.isNotEmpty ? msg : 'Logged in from another device.');
          return;
        }

        if (data['status'] == 'success') {

          final profileMap = Map<String, dynamic>.from(data['profile']);
          final acceptedTrips = profileMap['acceptedTrips'] ?? 0;

          if (profileMap['isBlocked'] == true) {

            _handleLogout('Access Blocked by Admin. Please contact support.');

            return;

          }

          final bool dailyActive = profileMap['isDailyLimitActive'] ?? false;

          final int dailyEnd = profileMap['dailyLimitEndTime'] ?? 0;

          final int dailyTrips = profileMap['dailyTripCount'] ?? 0;

          final double dailyEarn = (profileMap['dailyEarnings'] as num?)?.toDouble() ?? 0.0;
          final bool isAdPassActive = profileMap['isAdPassActive'] ?? false;
          final double adHoursRem = (profileMap['adPassHoursRemaining'] as num?)?.toDouble() ?? 0.0;

          setState(() {

            _totalAccepted = acceptedTrips;

            _dailyTripCount = dailyTrips;
            _isAdRequired = !isAdPassActive;
            _adHoursRemaining = adHoursRem;

            _dailyEarnings = dailyEarn;

          });

          _applySubscriptionPayload(profileMap);

          if (dailyActive && dailyEnd > DateTime.now().millisecondsSinceEpoch) {

            _handleDailyLimitTriggered(dailyEnd, dailyTrips, dailyEarn);

          }

        }

      }

    } catch (_) {}

  }



  void _applySubscriptionPayload(Map<String, dynamic> payload) {
    final bool isFree = payload['isFreeByAdmin'] == true;
    final String plan = (payload['subscriptionPlan'] ?? 'none').toString();
    int expiryMs = (payload['expiryTimestamp'] as num?)?.toInt() ?? 0;
    if (expiryMs == 0 && payload['expiryDate'] != null) {
      final parsed = DateTime.tryParse(payload['expiryDate'].toString());
      if (parsed != null) expiryMs = parsed.millisecondsSinceEpoch;
    }
    final int serverTime = (payload['serverTime'] as num?)?.toInt() ?? 0;
    if (serverTime > 0) {
      _serverTimeOffsetMs = serverTime - DateTime.now().millisecondsSinceEpoch;
    }

    if (!mounted) return;
    setState(() {
      _isFreeByAdmin = isFree;
      _subscriptionPlan = plan;
      _expiryTimestampMs = expiryMs;
      _isSubscriptionLoaded = true;
      _remainingSeconds = (!isFree && _hasActiveAccess)
          ? ((_expiryTimestampMs - _currentServerNowMs) / 1000).ceil().clamp(0, 99999999)
          : 0;
    });

    SharedPreferences.getInstance().then((prefs) {
      prefs.setBool('isFreeByAdmin', isFree);
      prefs.setString('subscriptionPlan', plan);
      prefs.setInt('expiryTimestampMs', expiryMs);
      prefs.setInt('serverTimeOffsetMs', _serverTimeOffsetMs);
    });

    if (!_hasActiveAccess) {
      _disableAllApps();
    }

    _syncSubscriptionToNative();
    _startSubscriptionCountdownTimer();
    _checkSetupSummary();
  }

  Future<void> _syncSubscriptionToNative() async {
    try {
      await _channel.invokeMethod('setSubscriptionState', {
        'active': _hasActiveAccess,
        'isFreeByAdmin': _isFreeByAdmin,
        'expiryTimestampMs': _expiryTimestampMs,
      });
    } catch (e) {
      debugPrint('[SubscriptionSync] Native sync error: $e');
    }
  }

  void _startSubscriptionCountdownTimer() {
    _subscriptionCountdownTimer?.cancel();
    if (_isFreeByAdmin || !_hasActiveAccess) return;

    _subscriptionCountdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_isFreeByAdmin) {
        timer.cancel();
        return;
      }
      final diffMs = _expiryTimestampMs - _currentServerNowMs;
      if (diffMs <= 0) {
        timer.cancel();
        final wasTrial = _subscriptionPlan == 'trial';
        setState(() {
          _remainingSeconds = 0;
        });
        _disableAllApps();
        _syncSubscriptionToNative();
        _showSnack(
          wasTrial
              ? (isTamil
                  ? 'ನಿಮ್ಮ 5 ದಿನಗಳ ಉಚಿತ ಟ್ರಯಲ್ ಅವಧಿ ಮುಗಿದಿದೆ. ಮುಂದುವರಿಸಲು Subscribe ಮಾಡಿ.'
                  : 'Your 5-day free trial has ended. Please subscribe to continue.')
              : (isTamil
                  ? 'ನಿಮ್ಮ Subscription ಅವಧಿ ಮುಗಿದಿದೆ. ಮುಂದುವರಿಸಲು ಮತ್ತೆ Subscribe ಮಾಡಿ.'
                  : 'Your subscription has expired. Please subscribe to continue.'),
        );
      } else {
        setState(() {
          _remainingSeconds = (diffMs / 1000).ceil();
        });
      }
    });
  }

  String _formatRemainingDuration(int totalSeconds) {
    if (totalSeconds <= 0) return '00:00:00';
    final int days = totalSeconds ~/ 86400;
    final int hours = (totalSeconds % 86400) ~/ 3600;
    final int mins = (totalSeconds % 3600) ~/ 60;
    final int secs = totalSeconds % 60;
    final hStr = hours.toString().padLeft(2, '0');
    final mStr = mins.toString().padLeft(2, '0');
    final sStr = secs.toString().padLeft(2, '0');
    if (days > 0) {
      return '${days}d ${hStr}h ${mStr}m ${sStr}s';
    }
    return '$hStr:$mStr:$sStr';
  }

  Future<void> _openPaymentPage() async {
    final driverId = _driverId;
    if (driverId == null || driverId.isEmpty) {
      _showSnack(isTamil ? 'ಮೊದಲು Login ಮಾಡಿ.' : 'Please login first.');
      return;
    }
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PaymentPage(
          driverId: driverId,
          isTamil: isTamil,
          isDarkMode: isDarkMode,
          hasActivePaidPlan: _isPaidSubscriptionActive,
          currentPlan: _subscriptionPlan,
          expiryTimestampMs: _expiryTimestampMs,
        ),
      ),
    );
    if (!mounted) return;
    _checkServiceStatus();
    if (result is Map) {
      _applySubscriptionPayload(Map<String, dynamic>.from(result));
    } else {
      _fetchAcceptedTripsFromDB();
    }
  }



    // ── Version Check & Force Update ──────────────────────────────────────────



  Future<void> _loadAppVersion() async {

    try {

      final info = await PackageInfo.fromPlatform();

      if (mounted) {

        setState(() {

          _currentAppVersion = info.version;

        });

      } else {

        _currentAppVersion = info.version;

      }

    } catch (_) {}



    // Sync app version to backend via socket and HTTP

    if (_driverId != null) {

      if (_socket != null && _socket!.connected) {

        _socket?.emit('identifySikkithu', {

          'driverId': _driverId,

          'appVersion': _currentAppVersion,

        });

      }

      _fetchAcceptedTripsFromDB();

    }



    _checkForUpdate();

  }



  Future<void> _checkForUpdate() async {

    try {

      final response = await http

          .get(Uri.parse('http://43.205.135.3:3000/api/sikkithu/version'))

          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {

        final data = jsonDecode(response.body);

        final latestVersion = data['latestVersion'] as String? ?? '1.0.0';

        final apkUrl = data['apkUrl'] as String? ?? '';

        if (_isVersionOlder(_currentAppVersion, latestVersion)) {

          _showForceUpdateDialog(latestVersion, apkUrl);

        }

      }

    } catch (e) {

      debugPrint('Check update error: $e');

    }

  }



  bool _isVersionOlder(String current, String latest) {

    List<int> parse(String v) => v.split('.').map((s) => int.tryParse(s) ?? 0).toList();

    final c = parse(current);

    final l = parse(latest);

    for (int i = 0; i < 3; i++) {

      final cv = i < c.length ? c[i] : 0;

      final lv = i < l.length ? l[i] : 0;

      if (cv < lv) return true;

      if (cv > lv) return false;

    }

    return false;

  }



  void _showForceUpdateDialog(String version, String apkUrl) {
    if (!mounted) return;
    _disableAllApps();
    AppUpdateDialog.show(context, latestVersion: version, apkUrl: apkUrl);
  }



  // ── Daily Limit Cooldown Handlers ──────────────────────────────────────────



  void _handleDailyLimitTriggered(int endTime, int trips, double earnings) {

    for (final app in kApps) {

      if (_appEnabled[app.id] == true) {

        _setAppEnabled(app.id, false);

      }

    }



    setState(() {

      _isDailyLimitActive = true;

      _dailyLimitEndTime = endTime;

      _dailyTripCount = trips;

      _dailyEarnings = earnings;

    });



    _startDailyCountdownTimer();

    _scheduleBlockEndNotification(endTime);



    if (!_isDailyLimitDialogShowing && mounted) {

      _showDailyLimitDialog();

    }

  }



  void _startDailyCountdownTimer() {

    _dailyLimitCountdownTimer?.cancel();

    _dailyLimitCountdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {

      final remaining = _dailyLimitEndTime - DateTime.now().millisecondsSinceEpoch;

      if (remaining <= 0) {

        timer.cancel();

        _cancelBlockEndNotification();

        setState(() {

          _isDailyLimitActive = false;

          _dailyLimitEndTime = 0;

        });

        if (_isDailyLimitDialogShowing) {

          Navigator.of(context, rootNavigator: true).pop();

          _isDailyLimitDialogShowing = false;

        }

        _showAppNotification(

          isTamil ? 'Sikkithu - 12 ಗಂಟೆಗಳ ನಿರ್ಬಂಧ ಮುಗಿದಿದೆ!' : 'Sikkithu - 12hr Block Ended',

          isTamil

              ? 'ನಿಮ್ಮ ನಿರ್ಬಂಧವನ್ನು ತೆಗೆದುಹಾಕಲಾಗಿದೆ! ಈಗ ನೀವು ಆ್ಯಪ್ ಅನ್ನು ಬಳಸಬಹುದು.'

              : 'Your block is removed and you can use the app now.',

          id: 1005,

        );

        if (mounted) {

          ScaffoldMessenger.of(context).showSnackBar(

            const SnackBar(

              content: Text('✅ 12-hour limit completed! You can now turn ON apps.'),

              backgroundColor: Colors.green,

            ),

          );

        }

      } else {

        if (mounted) setState(() {});

      }

    });

  }



  void _showDailyLimitDialog() {

    if (!mounted || _isDailyLimitDialogShowing) return;

    _isDailyLimitDialogShowing = true;



    showDialog(

      context: context,

      barrierDismissible: false,

      builder: (ctx) {

        return WillPopScope(

          onWillPop: () async => false,

          child: StatefulBuilder(

            builder: (ctx, setDialogState) {

              final remaining = _dailyLimitEndTime - DateTime.now().millisecondsSinceEpoch;

              if (remaining <= 0) {

                WidgetsBinding.instance.addPostFrameCallback((_) {

                  if (Navigator.canPop(ctx)) Navigator.pop(ctx);

                });

                return const SizedBox.shrink();

              }



              final hours = remaining ~/ 3600000;

              final minutes = (remaining % 3600000) ~/ 60000;

              final seconds = (remaining % 60000) ~/ 1000;



              Timer(const Duration(seconds: 1), () {

                if (ctx.mounted) setDialogState(() {});

              });



              final timeFormatted =

                  '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';



              return AlertDialog(

                backgroundColor: AppThemeColors.dialogBg,

                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

                title: Row(

                  children: [

                    const Icon(Icons.timer_off_outlined, color: Colors.redAccent, size: 28),

                    const SizedBox(width: 8),

                    Text(

                      isTamil ? 'ಇಂದಿನ ಮಿತಿ ಮುಗಿದಿದೆ!' : "Today's Limit Reached!",

                      style: TextStyle(color: AppThemeColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 16),

                    ),

                  ],

                ),

                content: Column(

                  mainAxisSize: MainAxisSize.min,

                  children: [

                    Text(

                      isTamil

                          ? 'ಇಂದು ನೀವು $_dailyTripCount ರೈಡ್‌ಗಳು / ₹${_dailyEarnings.toStringAsFixed(0)} ಗಳಿಸಿದ್ದೀರಿ.\n(ಮಿತಿ: 6 ರೈಡ್‌ಗಳು ಅಥವಾ ₹1000)'

                          : 'You have completed $_dailyTripCount trips / ₹${_dailyEarnings.toStringAsFixed(0)} today.\n(Limit: 6 trips or ₹1000)',

                      style: const TextStyle(color: Colors.white70, fontSize: 13),

                      textAlign: TextAlign.center,

                    ),

                    const SizedBox(height: 16),

                    Container(

                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),

                      decoration: BoxDecoration(

                        color: Colors.red.withOpacity(0.15),

                        borderRadius: BorderRadius.circular(12),

                        border: Border.all(color: Colors.redAccent.withOpacity(0.4)),

                      ),

                      child: Column(

                        children: [

                          Text(

                            isTamil ? 'ಮತ್ತೆ ಆನ್ ಮಾಡಲು ಉಳಿದಿರುವ ಸಮಯ:' : 'Time remaining to unlock:',

                            style: TextStyle(color: AppThemeColors.textMuted, fontSize: 11),

                          ),

                          const SizedBox(height: 6),

                          Text(

                            timeFormatted,

                            style: const TextStyle(

                              color: Colors.redAccent,

                              fontSize: 32,

                              fontWeight: FontWeight.bold,

                              fontFeatures: [FontFeature.tabularFigures()],

                            ),

                          ),

                        ],

                      ),

                    ),

                    const SizedBox(height: 12),

                    Text(

                      isTamil

                          ? '12 ಗಂಟೆಗಳು ಮುಗಿಯುವವರೆಗೆ ಆಟೋ ಕ್ಲಿಕ್ಕರ್ ಕಾರ್ಯನಿರ್ವಹಿಸುವುದಿಲ್ಲ.'

                          : 'Sikkithu is disabled for 12 hours. Please wait.',

                      style: const TextStyle(color: Colors.white38, fontSize: 11),

                      textAlign: TextAlign.center,

                    ),

                  ],

                ),

                actions: [

                  TextButton(

                    onPressed: () {

                      _isDailyLimitDialogShowing = false;

                      Navigator.pop(ctx);

                    },

                    child: const Text('OK', style: TextStyle(color: Color(0xFFFFCC00), fontWeight: FontWeight.bold)),

                  ),

                ],

              );

            },

          ),

        );

      },

    ).then((_) {

      _isDailyLimitDialogShowing = false;

    });

  }



  // Old manual QR unlock/unpaid dialogs removed; handled by _applySubscriptionPayload & PaymentPage.



  Future<void> _checkServiceStatus() async {

    try {

      final bool result = await _channel.invokeMethod('isServiceEnabled') ?? false;

      if (mounted) setState(() => _serviceActive = result);

    } catch (_) {

      if (mounted) setState(() => _serviceActive = false);

    }

  }

  Future<void> _setAccessibilityEnabled(bool value) async {
    try {
      final res = await _channel.invokeMethod<Map>('setAccessibilityEnabled', {'enabled': value});
      if (mounted && res != null) {
        setState(() => _serviceActive = res['isEnabled'] == true);
      }
    } catch (_) {}
    _checkSetupSummary();
  }



  Future<void> _disableAccessibilityForBanking() async {

    try {

      await _channel.invokeMethod('disableAccessibility');

      if (mounted) {

        setState(() => _serviceActive = false);

        ScaffoldMessenger.of(context).showSnackBar(

          SnackBar(

            content: Text(

              isTamil

                  ? '🏦 Banking Mode ಸಕ್ರಿಯಗೊಳಿಸಲಾಗಿದೆ!\nAccessibility ನಿಲ್ಲಿಸಲಾಗಿದೆ. ಈಗ GPay, PhonePe ಬಳಸಬಹುದು.'

                  : '🏦 Banking Mode Enabled!\nAccessibility disabled. You can now use banking apps safely.',

              style: const TextStyle(fontWeight: FontWeight.bold),

            ),

            backgroundColor: const Color(0xFF00C853),

            duration: const Duration(seconds: 4),

          ),

        );

      }

    } catch (e) {

      debugPrint('Error disabling accessibility: $e');

    }

  }



  Future<void> _setHUDEnabled(bool value) async {

    setState(() => _isHUDEnabled = value);

    try {

      await _channel.invokeMethod('setHUDEnabled', {'enabled': value});

    } catch (_) {}

  }

  Future<void> _setAutoDeclineEnabled(bool value) async {
    setState(() => _autoDeclineEnabled = value);
    try {
      await _channel.invokeMethod('setAutoDecline', {'enabled': value});
    } catch (_) {}
  }

  Future<void> _saveAvoidDropSettings() async {
    try {
      await _channel.invokeMethod('setAvoidDropSettings', {
        'enabled': _avoidDropEnabled,
        'locationsJson': jsonEncode(_avoidDropLocations),
      });
    } catch (_) {}
  }

  void _addAvoidDropLocation() {
    final text = _avoidDropController.text.trim();
    if (text.isEmpty) return;
    final alreadyExists = _avoidDropLocations.any(
      (e) => e.toLowerCase() == text.toLowerCase(),
    );
    if (!alreadyExists) {
      setState(() {
        _avoidDropLocations.add(text);
        _avoidDropController.clear();
      });
      _saveAvoidDropSettings();
    } else {
      _avoidDropController.clear();
    }
  }

  void _removeAvoidDropLocation(String loc) {
    setState(() {
      _avoidDropLocations.remove(loc);
    });
    _saveAvoidDropSettings();
  }



  // ── Profile Methods ──



  Future<void> _saveProfiles() async {
    final jsonStr = jsonEncode(_profiles.map((p) => p.toJson()).toList());
    final activeLocsList = <String>[];
    for (final p in _profiles) {
      if (p.isActive) {
        final split = p.locations.split(RegExp(r'[,;\n]')).map((s) => s.trim()).where((s) => s.isNotEmpty);
        activeLocsList.addAll(split);
      }
    }
    final activeLocations = activeLocsList.join(',');

    try {
      await _channel.invokeMethod('setLocationProfiles', {
        'profilesJson': jsonStr,
        'activeLocations': activeLocations,
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('locationProfiles', jsonStr);
      await prefs.setString('global_active_locations', activeLocations);
    } catch (_) {}
  }

  Future<void> _openLocationProfilesPage() async {
    final activeSmartFareApps = kApps
        .where((a) => _smartFareModeEnabled[a.id] == true)
        .map((a) => a.name)
        .toList();

    final updatedProfiles = await Navigator.push<List<LocationProfile>>(
      context,
      MaterialPageRoute(
        builder: (context) => LocationProfilesPage(
          profiles: _profiles,
          isTamil: isTamil,
          isDarkMode: isDarkMode,
          isSmartFareActive: activeSmartFareApps.isNotEmpty,
          smartFareApps: activeSmartFareApps,
        ),
      ),
    );

    if (updatedProfiles != null && mounted) {
      final hasActive = updatedProfiles.any((p) => p.isActive);
      bool shouldSyncAvoidDrop = false;
      setState(() {
        _profiles = updatedProfiles;
        if (hasActive) {
          // If any profile is turned ON, turn OFF Smart Fare Mode for all apps
          for (final app in kApps) {
            if (_smartFareModeEnabled[app.id] == true) {
              _smartFareModeEnabled[app.id] = false;
              _setSmartFareMode(app.id, false);
            }
          }
          if (_avoidDropEnabled) {
            _avoidDropEnabled = false;
            shouldSyncAvoidDrop = true;
          }
        }
      });
      if (shouldSyncAvoidDrop) {
        _saveAvoidDropSettings();
      }
      _saveProfiles();
    }
    _checkSetupSummary();
  }

  void _showAppEnableConfirmationDialog(AppInfo app) {
    if (app.id == 'zomato') {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppThemeColors.dialogBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.swipe_right_rounded, color: Color(0xFFE23744)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Zomato Auto Swipe',
                  style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Text(
            isTamil
                ? 'Zomato ನಲ್ಲಿ ಆಹಾರ ಡೆಲಿವರಿ ಆರ್ಡರ್ ಬಂದಾಗ "Swipe to accept" ಬಟನ್ ಸ್ವಯಂಚಾಲಿತವಾಗಿ ಸ್ವೈಪ್ ಮಾಡಿ ಸ್ವೀಕರಿಸುತ್ತದೆ.'
                : 'When a Zomato order arrives, the "Swipe to accept" slider will be automatically swiped to accept the order.',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Cancel'), style: const TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE23744),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _setAppEnabled(app.id, true);
              },
              child: Text(
                isTamil ? 'ಪ್ರಾರಂಭಿಸಿ (Start)' : 'START',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
      return;
    }

    final isSmartFare = _smartFareModeEnabled[app.id] ?? false;

    if (isSmartFare) {
      final pMin = _pickupRanges[app.id]!.start.toStringAsFixed(1);
      final pMax = _pickupRanges[app.id]!.end.toStringAsFixed(1);
      final dMin = _dropRanges[app.id]!.start.toStringAsFixed(1);
      final dMax = _dropRanges[app.id]!.end.toStringAsFixed(1);
      final prMin = _priceRanges[app.id]!.start.toStringAsFixed(0);
      final prMax = _priceRanges[app.id]!.end.toStringAsFixed(0);

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppThemeColors.dialogBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.flash_on, color: Color(0xFF2979FF)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${app.name} - Smart Fare Confirm',
                  style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF2979FF).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: Color(0xFF2979FF), size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isTamil
                            ? 'Smart Fare ಆನ್ ಆಗಿದೆ. Drop Location ಹೆಸರನ್ನು ನೋಡಲಾಗುವುದಿಲ್ಲ.'
                            : 'Smart Fare is ON. Drop location name is NOT required.',
                        style: const TextStyle(color: Color(0xFF2979FF), fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isTamil ? 'ಉಳಿಸಿದ ಫಿಲ್ಟರ್‌ಗಳು:' : 'Saved Filter Range:',
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 6),
              _buildDialogInfoRow(Icons.directions_walk, 'Pickup', '$pMin - $pMax KM'),
              _buildDialogInfoRow(Icons.pin_drop, 'Drop', '$dMin - $dMax KM'),
              _buildDialogInfoRow(Icons.currency_rupee, 'Fare', '₹$prMin - ₹$prMax'),
              const SizedBox(height: 12),
              Text(
                isTamil
                    ? 'ಈ ಮಿತಿಗಳ ಒಳಗೆ ಬರುವ ರೈಡ್‌ಗಳನ್ನು ಸ್ವಯಂಚಾಲಿತವಾಗಿ ಸ್ವೀಕರಿಸಲಾಗುತ್ತದೆ.'
                    : 'Rides falling within these limits will be automatically accepted.',
                style: const TextStyle(color: Colors.white54, fontSize: 11, fontStyle: FontStyle.italic),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Cancel'), style: const TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2979FF),
                foregroundColor: AppThemeColors.textPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _setAppEnabled(app.id, true);
              },
              child: Text(
                isTamil ? 'ದೃಢೀಕರಿಸಿ (Confirm)' : 'CONFIRM & START',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    } else {
      final activeProfiles = _profiles.where((p) => p.isActive).toList();

      if (activeProfiles.isEmpty) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppThemeColors.dialogBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Color(0xFFFFCC00)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No Active Profile',
                    style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: Text(
              isTamil
                  ? 'ಯಾವುದೇ Location Profile ಆನ್ ಆಗಿಲ್ಲ! Sikkithu ಕಾರ್ಯನಿರ್ವಹಿಸಲು ಕನಿಷ್ಠ ಒಂದು Profile ಆನ್ ಆಗಿರಬೇಕು, ಅಥವಾ Smart Fare Mode ಬಳಸಿ.'
                  : 'No Location Profile is turned ON! You must activate at least one profile to accept rides, or enable Smart Fare Mode.',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(t('Cancel'), style: const TextStyle(color: Colors.white54)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFCC00),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _openLocationProfilesPage();
                },
                child: Text(
                  isTamil ? 'Profiles' : 'Profiles',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
        return;
      }

      final pMin = _pickupRanges[app.id]!.start.toStringAsFixed(1);
      final pMax = _pickupRanges[app.id]!.end.toStringAsFixed(1);
      final dMin = _dropRanges[app.id]!.start.toStringAsFixed(1);
      final dMax = _dropRanges[app.id]!.end.toStringAsFixed(1);
      final prMin = _priceRanges[app.id]!.start.toStringAsFixed(0);
      final prMax = _priceRanges[app.id]!.end.toStringAsFixed(0);

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppThemeColors.dialogBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.check_circle_outline, color: Color(0xFF00C853)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${app.name} - Confirm Start',
                  style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isTamil ? 'ಸಕ್ರಿಯ ಲೊಕೇಶನ್ ಪ್ರೊಫೈಲ್‌ಗಳು:' : 'Active Location Profiles:',
                  style: const TextStyle(color: Color(0xFF00C853), fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                ...activeProfiles.map((p) => Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A2A2A),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF00C853).withOpacity(0.4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '🏡 ${p.name}',
                            style: TextStyle(color: AppThemeColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            p.locations,
                            style: TextStyle(color: AppThemeColors.textSecondary, fontSize: 11),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    )),
                const SizedBox(height: 10),
                Text(
                  isTamil ? 'ಫಿಲ್ಟರ್ ಮಿತಿಗಳು:' : 'Filter Limits:',
                  style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12),
                ),
                const SizedBox(height: 6),
                _buildDialogInfoRow(Icons.directions_walk, 'Pickup', '$pMin - $pMax KM'),
                _buildDialogInfoRow(Icons.pin_drop, 'Drop', '$dMin - $dMax KM'),
                _buildDialogInfoRow(Icons.currency_rupee, 'Fare', '₹$prMin - ₹$prMax'),
                const SizedBox(height: 10),
                Text(
                  isTamil
                      ? 'ಮೇಲಿನ Active Profile Drop Location ಮ್ಯಾಚ್ ಆದರೆ ಮಾತ್ರ ರೈಡ್ ಸ್ವೀಕರಿಸಲಾಗುತ್ತದೆ.'
                      : 'Rides will ONLY be accepted if the drop location matches these active profiles and limits.',
                  style: const TextStyle(color: Colors.white54, fontSize: 11, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Cancel'), style: const TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00C853),
                foregroundColor: AppThemeColors.textPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _setAppEnabled(app.id, true);
              },
              child: Text(
                isTamil ? 'ದೃಢೀಕರಿಸಿ (Confirm)' : 'CONFIRM & START',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildDialogInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.white54),
          const SizedBox(width: 6),
          Text('$label: ', style: const TextStyle(color: Colors.white54, fontSize: 11)),
          Text(value, style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 11, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Future<void> _setAppEnabled(String appId, bool value) async {

    setState(() => _appEnabled[appId] = value);

    try {

      await _channel.invokeMethod('setAppEnabled', {'appId': appId, 'enabled': value});

      if (appId == 'rapido' && value) {
        await _channel.invokeMethod('setRapidoClickDelay', {'delayMs': _rapidoClickDelay});
      }

    } catch (_) {}
    _checkSetupSummary();

    // Note: HUD Floating icon auto-enable disabled per user request (kept off until manually enabled).

  }

  // Rapido Custom Click Speed / Delay (0ms, 1ms, 10ms, 50ms)
  Future<void> _setRapidoClickDelay(int delayMs) async {
    setState(() => _rapidoClickDelay = delayMs);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('rapido_click_delay', delayMs);
    try {
      await _channel.invokeMethod('setRapidoClickDelay', {'delayMs': delayMs});
    } catch (e) {
      debugPrint('[RapidoClickDelay] Error: $e');
    }
  }







  // Smart Fare Mode toggle method

  Future<void> _setSmartFareMode(String appId, bool value) async {

    bool shouldSyncAvoidDrop = false;
    setState(() {
      _smartFareModeEnabled[appId] = value;
      if (!value && !_smartFareModeEnabled.values.any((v) => v) && _avoidDropEnabled) {
        _avoidDropEnabled = false;
        shouldSyncAvoidDrop = true;
      }
    });

    try {

      await _channel.invokeMethod('setSmartFareMode', {'appId': appId, 'enabled': value});
      if (shouldSyncAvoidDrop) {
        await _saveAvoidDropSettings();
      }

    } catch (_) {}
    _checkSetupSummary();

  }



  // Smart Fare conflict dialog

  void _showSmartFareConflictDialog() {

    showDialog(

      context: context,

      builder: (ctx) => AlertDialog(

        backgroundColor: AppThemeColors.dialogBg,

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

        title: Row(

          children: [

            Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent, size: 26),

            SizedBox(width: 8),

            Text('Mode Conflict!', style: TextStyle(color: AppThemeColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 16)),

          ],

        ),

        content: Text(

          isTamil

              ? 'Smart Fare Mode ಮತ್ತು Location Profile ಎರಡನ್ನೂ ಒಂದೇ ಸಮಯದಲ್ಲಿ ON ಮಾಡಲು ಸಾಧ್ಯವಿಲ್ಲ.\\n\\n'

                'ಮೊದಲು Location Profiles section ನಲ್ಲಿರುವ ಎಲ್ಲಾ toggles ಅನ್ನು OFF ಮಾಡಿ, ನಂತರ Smart Fare Mode ON ಮಾಡಬಹುದು.'

              : 'Smart Fare Mode and Location Profile cannot be ON at the same time.\\n\\n'

                'Please turn OFF all Location Profiles first, then enable Smart Fare Mode.',

          style: const TextStyle(color: Colors.white70, height: 1.5, fontSize: 13),

        ),

        actions: [

          SizedBox(

            width: double.infinity,

            child: TextButton(

              onPressed: () => Navigator.pop(ctx),

              child: Text(

                isTamil ? 'ಸರಿ (OK)' : 'Got it',

                style: const TextStyle(color: Color(0xFFFFCC00), fontWeight: FontWeight.bold, fontSize: 15),

              ),

            ),

          ),

        ],

      ),

    );

  }



  Future<void> _saveAppFilters(String appId) async {

    try {

      await _channel.invokeMethod('setAppFilters', {

        'appId': appId,

        'pickupMin': _pickupRanges[appId]!.start,

        'pickupMax': _pickupRanges[appId]!.end,

        'dropMin': _dropRanges[appId]!.start,

        'dropMax': _dropRanges[appId]!.end,

        'priceMin': _priceRanges[appId]!.start,

        'priceMax': _priceRanges[appId]!.end,

      });

    } catch (_) {}

  }

  Future<void> _saveGlobalFilters() async {
    try {
      await _channel.invokeMethod('setGlobalFilters', {
        'pickupMin': _globalPickupRange.start,
        'pickupMax': _globalPickupRange.end,
        'dropMin': _globalDropRange.start,
        'dropMax': _globalDropRange.end,
        'priceMin': _globalPriceRange.start,
        'priceMax': _globalPriceRange.end,
      });

      // Synchronize in-memory per-app ranges
      for (final app in kApps) {
        _pickupRanges[app.id] = _globalPickupRange;
        _dropRanges[app.id] = _globalDropRange;
        _priceRanges[app.id] = _globalPriceRange;
        _hasUnsavedFilters[app.id] = false;
      }

      setState(() {
        _hasUnsavedGlobalFilters = false;
      });
      _checkSetupSummary();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isTamil ? '✅ ಎಲ್ಲಾ ಆ್ಯಪ್‌ಗಳಿಗಾಗಿ ಫಿಲ್ಟರ್‌ಗಳನ್ನು ಉಳಿಸಲಾಗಿದೆ!' : '✅ Global filters saved for all apps!',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            backgroundColor: const Color(0xFF00C853),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (_) {}
  }







  void _openAccessibilitySettings() {

    _channel.invokeMethod('openAccessibilitySettings');

  }

  Future<void> _checkSetupSummary() async {
    try {
      final res = await _channel.invokeMethod<Map>('getSetupCheckupStatus');
      if (!mounted || res == null) return;

      final bool isAccessibility = res['isAccessibilityEnabled'] == true;
      final bool isBatteryOk = res['isBatteryOptimizationDisabled'] == true;
      final bool isOverlayOk = res['canDrawOverlays'] == true;
      final bool isNotifOk = res['isNotificationGranted'] == true;
      final bool isAnimationsOk = res['areAnimationsDisabled'] == true;
      final bool isSubOk = _hasActiveAccess || (res['hasActiveSubscription'] == true);

      final rawApps = res['enabledAppIds'];
      final List<String> enabledApps = rawApps is List
          ? rawApps.map((e) => e.toString()).toList()
          : <String>[];
      final bool isAnyAppOn = enabledApps.isNotEmpty;
      final bool isAdbAppOn = enabledApps.contains('ola') || enabledApps.contains('uber');
      final bool isHardwareOk = res['isAdbConnected'] == true;

      final int activeLocCount = (res['activeLocationsCount'] as num?)?.toInt() ?? 0;
      final bool isSmartFare = res['isSmartFareActive'] == true;
      final bool isFilterReady = (activeLocCount > 0 || isSmartFare) && !_hasUnsavedGlobalFilters;

      int missing = 0;
      if (!isAccessibility) missing++;
      if (!isBatteryOk) missing++;
      if (!isOverlayOk) missing++;
      if (!isSubOk) missing++;
      if (!isAnyAppOn) missing++;
      if (!isFilterReady) missing++;
      if (!isNotifOk) missing++;
      if (!isAnimationsOk) missing++;
      if (isAdbAppOn && !isHardwareOk) missing++;

      setState(() {
        _setupMissingCount = missing;
        _isSetupCheckupLoaded = true;
      });
    } catch (_) {}
  }

  Future<void> _openSetupCheckupPage() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => SetupCheckupPage(
          onOpenPayment: _openPaymentPage,
          onOpenLocationProfiles: _openLocationProfilesPage,
          initialHasActiveSubscription: _hasActiveAccess,
          initialHasUnsavedGlobalFilters: _hasUnsavedGlobalFilters,
        ),
      ),
    );
    if (!mounted) return;
    await _checkServiceStatus();
    await _checkAdbStatus();
    await _checkSetupSummary();

    if (result == 'scroll_apps' || result == 'scroll_filters') {
      if (_currentNavIndex != 0) {
        setState(() => _currentNavIndex = 0);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final targetContext = result == 'scroll_apps'
            ? _appsSectionKey.currentContext
            : _globalFilterCardKey.currentContext;
        if (targetContext != null) {
          Scrollable.ensureVisible(
            targetContext,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeInOut,
          );
        }
      });
    }
  }

  Widget _buildSetupCheckupCard() {
    final bool allReady = _isSetupCheckupLoaded && _setupMissingCount == 0;
    final Color accentColor = !_isSetupCheckupLoaded
        ? const Color(0xFF00E5FF)
        : (allReady ? const Color(0xFF00E676) : const Color(0xFFFF5252));

    return InkWell(
      onTap: _openSetupCheckupPage,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: !_isSetupCheckupLoaded
                ? (isDarkMode
                    ? [const Color(0xFF0B1426), const Color(0xFF10203A)]
                    : [Colors.white, const Color(0xFFF0F9FF)])
                : (allReady
                    ? (isDarkMode
                        ? [const Color(0xFF062518), const Color(0xFF0B1426)]
                        : [const Color(0xFFECFDF5), Colors.white])
                    : (isDarkMode
                        ? [const Color(0xFF281016), const Color(0xFF161326)]
                        : [const Color(0xFFFEF2F2), const Color(0xFFFFF7ED)])),
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accentColor.withValues(alpha: 0.7), width: 1.4),
          boxShadow: [
            BoxShadow(
              color: accentColor.withValues(alpha: 0.12),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor.withValues(alpha: 0.16),
                border: Border.all(color: accentColor.withValues(alpha: 0.5)),
              ),
              child: Icon(
                !_isSetupCheckupLoaded
                    ? Icons.fact_check_rounded
                    : (allReady ? Icons.verified_rounded : Icons.build_circle_rounded),
                color: accentColor,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isTamil ? 'Setup Checkup (ಸಿದ್ಧತೆ ಸ್ಥಿತಿ)' : 'Setup Checkup',
                    style: TextStyle(
                      color: AppThemeColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    !_isSetupCheckupLoaded
                        ? (isTamil ? 'ಸೆಟ್ಟಿಂಗ್‌ಗಳನ್ನು ಪರಿಶೀಲಿಸಲಾಗುತ್ತಿದೆ...' : 'Checking permissions & setup...')
                        : (allReady
                            ? (isTamil
                                ? '✅ ಎಲ್ಲವೂ ಸಿದ್ಧ! Auto Clicker ಕಾರ್ಯನಿರ್ವಹಿಸಲು ಸಿದ್ಧವಾಗಿದೆ'
                                : '✅ All Set! Ready to auto-accept rides')
                            : (isTamil
                                ? '⚠️ $_setupMissingCount ಸೆಟ್ಟಿಂಗ್‌ಗಳನ್ನು ಸರಿಪಡಿಸಬೇಕು'
                                : '⚠️ $_setupMissingCount item${_setupMissingCount == 1 ? '' : 's'} need attention')),
                    style: TextStyle(
                      color: !_isSetupCheckupLoaded
                          ? AppThemeColors.textSecondary
                          : (allReady
                              ? (isDarkMode ? const Color(0xFF86EFAC) : const Color(0xFF166534))
                              : (isDarkMode ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C))),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: accentColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    !_isSetupCheckupLoaded || allReady
                        ? (isTamil ? 'ನೋಡಿ' : 'Check')
                        : (isTamil ? 'ಸರಿಪಡಿಸಿ' : 'Fix Now'),
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right_rounded, color: Colors.black, size: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }



  // ─────────────────────────────────────────────────────────────────────────

  // Build

  // ─────────────────────────────────────────────────────────────────────────



  @override

  Widget build(BuildContext context) {

        return PopScope(
      canPop: _currentNavIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentNavIndex != 0) {
          _switchToTab(0);
        }
      },
      child: Scaffold(
      backgroundColor: AppThemeColors.scaffoldBg,
      appBar: _currentNavIndex == 0
          ? AppBar(
        titleSpacing: 16,
        backgroundColor: AppThemeColors.appBarBg,
        elevation: 0,
        systemOverlayStyle: isDarkMode ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF00E5FF).withOpacity(0.15),
                border: Border.all(color: const Color(0xFF00E5FF), width: 1.5),
              ),
              child: const Icon(Icons.person, color: Color(0xFF00E5FF), size: 20),
            ),
            const SizedBox(width: 10),
            Text(
              'Sikkithu',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 19,
                color: AppThemeColors.appBarTitle,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: _openSetupCheckupPage,
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF162544),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: (_isSetupCheckupLoaded && _setupMissingCount > 0)
                            ? const Color(0xFFFF5252).withValues(alpha: 0.7)
                            : const Color(0xFF00E5FF).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Icon(
                      Icons.fact_check_rounded,
                      color: (_isSetupCheckupLoaded && _setupMissingCount > 0)
                          ? const Color(0xFFFF5252)
                          : const Color(0xFF00E676),
                      size: 18,
                    ),
                  ),
                  if (_isSetupCheckupLoaded && _setupMissingCount > 0)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF5252),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$_setupMissingCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ProfilePage(
                      initialDriverId: _driverId,
                      initialIsDailyLimitActive: _isDailyLimitActive,
                      initialDailyLimitEndTime: _dailyLimitEndTime,
                      initialIsAdRequired: _isAdRequired,
                      initialAdHoursRemaining: _adHoursRemaining,
                    ),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF162544),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person, color: Color(0xFF38BDF8), size: 16),
                    const SizedBox(width: 6),
                    Text(
                      t('Open Profile'),
                      style: const TextStyle(
                        color: Color(0xFF38BDF8),
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      )
          : null,
      body: IndexedStack(
        index: _currentNavIndex,
        children: [
          SafeArea(
            child: SingleChildScrollView(
              key: const PageStorageKey('home_scroll'),
              controller: _homeScrollController,
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),

                  const SizedBox(height: 16),

                  _buildBankingModeCard(),

                  if (_hasSecureSettingsPermission) ...[
                    const SizedBox(height: 16),
                    _buildAccessibilityToggleCard(),
                  ] else if (!_serviceActive) ...[
                    const SizedBox(height: 16),
                    _buildAccessibilityWarningCard(),
                  ],

                  const SizedBox(height: 16),

                  _buildProfilesCard(),

                  const SizedBox(height: 16),

                  Container(
                    key: _globalFilterCardKey,
                    child: _buildGlobalFilterCard(),
                  ),

                  const SizedBox(height: 20),

                  // ── Apps Section Header ──
                  Text(
                    t('Apps'),
                    key: _appsSectionKey,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF00E5FF),
                      letterSpacing: 0.5,
                    ),
                  ),

                  const SizedBox(height: 12),

                  ...kApps.where((app) => app.id != 'zomato').map((app) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _buildAppCard(app),
                      )),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          RideHistoryPage(
            key: _rideHistoryKey,
            isEmbeddedTab: true,
          ),
          _buildSettingsTab(),
        ],
      ),
      bottomNavigationBar: _buildBottomNavBar(),
      ),
    );
  }

  Widget _buildSettingsTab() {
    return SafeArea(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppThemeColors.appBarBg,
              border: Border(
                bottom: BorderSide(
                  color: isDarkMode
                      ? const Color(0xFF00E5FF).withValues(alpha: 0.15)
                      : const Color(0xFFE2E8F0),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.settings_rounded, color: Color(0xFF00E5FF), size: 22),
                const SizedBox(width: 10),
                Text(
                  isTamil ? 'ಸೆಟ್ಟಿಂಗ್ಸ್' : 'Settings',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppThemeColors.appBarTitle,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              key: const PageStorageKey('settings_scroll'),
              controller: _settingsScrollController,
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCompactControlsRow(),

                  const SizedBox(height: 16),

                  _buildSubscriptionStatusBanner(),

                  const SizedBox(height: 16),

                  _buildSetupCheckupCard(),

                  const SizedBox(height: 16),

                  _buildAdbWirelessCard(),

                  const SizedBox(height: 16),

                  _buildHUDToggleCard(),

                  const SizedBox(height: 16),

                  _buildAutoDeclineCard(),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavBar() {
    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF0B1426) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDarkMode
                ? const Color(0xFF00E5FF).withValues(alpha: 0.2)
                : const Color(0xFFE2E8F0),
            width: 1,
          ),
        ),
      ),
      child: BottomNavigationBar(
        currentIndex: _currentNavIndex,
        onTap: _switchToTab,
        backgroundColor: Colors.transparent,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF00E5FF),
        unselectedItemColor: isDarkMode ? Colors.white54 : const Color(0xFF64748B),
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11.5),
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.home_outlined),
            activeIcon: const Icon(Icons.home_rounded),
            label: isTamil ? 'ಮುಖಪುಟ' : 'Home',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.history_outlined),
            activeIcon: const Icon(Icons.history_rounded),
            label: isTamil ? 'ರೈಡ್ ಇತಿಹಾಸ' : 'Ride History',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.settings_outlined),
            activeIcon: const Icon(Icons.settings_rounded),
            label: isTamil ? 'ಸೆಟ್ಟಿಂಗ್ಸ್' : 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _buildCompactControlsRow() {
    final cardBg = isDarkMode ? const Color(0xFF0B1426) : Colors.white;
    final borderColor = isDarkMode ? const Color(0xFF00E5FF).withOpacity(0.35) : const Color(0xFFCBD5E1);

    return Row(
      children: [
        // ── Language Toggle (1-Tap) ──
        Expanded(
          child: GestureDetector(
            onTap: () async {
              setState(() => isTamil = !isTamil);
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('isTamil', isTamil);
            },
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor, width: 1.2),
                boxShadow: isDarkMode
                    ? [BoxShadow(color: const Color(0xFF00E5FF).withOpacity(0.08), blurRadius: 6)]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.translate_rounded, size: 16, color: Color(0xFF00E5FF)),
                  const SizedBox(width: 6),
                  Text(
                    isTamil ? 'ಕನ್ನಡ' : 'English',
                    style: TextStyle(
                      color: AppThemeColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00E5FF).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      isTamil ? 'KN' : 'EN',
                      style: const TextStyle(
                        color: Color(0xFF00E5FF),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(width: 10),

        // ── Theme Toggle (1-Tap) ──
        Expanded(
          child: GestureDetector(
            onTap: () async {
              final newTheme = !isDarkMode;
              setState(() {
                isDarkMode = newTheme;
                isDarkModeNotifier.value = newTheme;
              });
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('isDarkMode', newTheme);
            },
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor, width: 1.2),
                boxShadow: isDarkMode
                    ? [BoxShadow(color: const Color(0xFF00E5FF).withOpacity(0.08), blurRadius: 6)]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isDarkMode ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    size: 16,
                    color: isDarkMode ? const Color(0xFF38BDF8) : const Color(0xFFF59E0B),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isDarkMode ? t('Dark Mode') : t('Light Mode'),
                    style: TextStyle(
                      color: AppThemeColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubscriptionStatusBanner() {
    if (!_isSubscriptionLoaded) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppThemeColors.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppThemeColors.cardBorder),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00E5FF)),
            ),
            const SizedBox(width: 12),
            Text(
              isTamil ? 'Subscription ಸ್ಥಿತಿ ಪರಿಶೀಲಿಸಲಾಗುತ್ತಿದೆ...' : 'Checking subscription status...',
              style: TextStyle(color: AppThemeColors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      );
    }

    // Case 1: Admin Free Access is ON
    if (_isFreeByAdmin) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDarkMode
                ? [const Color(0xFF06291A), const Color(0xFF082032)]
                : [const Color(0xFFECFDF5), const Color(0xFFE0F2FE)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF00E676), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00E676).withOpacity(0.15),
              blurRadius: 12,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF00E676).withOpacity(0.16),
                border: Border.all(color: const Color(0xFF00E676).withOpacity(0.6)),
              ),
              child: const Icon(Icons.verified_user_rounded, color: Color(0xFF00E676), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isTamil ? 'Admin ಉಚಿತ ಅನುಮತಿ ನೀಡಲಾಗಿದೆ' : 'Free Access Enabled by Admin',
                    style: TextStyle(
                      color: AppThemeColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isTamil
                        ? 'ಪಾವತಿ ಅಗತ್ಯವಿಲ್ಲ • ಎಲ್ಲಾ ವೈಶಿಷ್ಟ್ಯಗಳನ್ನು ತೆರೆಯಲಾಗಿದೆ'
                        : 'Full unlimited access active • No payment required',
                    style: TextStyle(color: AppThemeColors.textSecondary, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF00E676).withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF00E676)),
              ),
              child: const Text(
                'FREE',
                style: TextStyle(
                  color: Color(0xFF00E676),
                  fontWeight: FontWeight.bold,
                  fontSize: 10.5,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Case 2: 5-Day Free Trial OR Paid & Active — Live Countdown Timer
    if (_isFreeTrialActive || _isPaidSubscriptionActive) {
      final isTrial = _isFreeTrialActive;
      final accentColor = isTrial ? const Color(0xFF7C4DFF) : const Color(0xFF00E5FF);
      final planLabel = isTrial
          ? (isTamil ? '5 ದಿನಗಳ ಉಚಿತ ಟ್ರಯಲ್' : '5-Day Free Trial')
          : (_subscriptionPlan == 'weekly'
              ? (isTamil ? 'Weekly Plan (₹49)' : 'Weekly Plan • ₹49')
              : (isTamil ? 'Daily Plan (₹9)' : 'Daily Plan • ₹9'));
      final countdownText = _formatRemainingDuration(_remainingSeconds);

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDarkMode
                ? (isTrial
                    ? [const Color(0xFF1A1038), const Color(0xFF0B1426)]
                    : [const Color(0xFF0A1E38), const Color(0xFF0B1426)])
                : (isTrial
                    ? [const Color(0xFFEDE9FE), Colors.white]
                    : [const Color(0xFFE0F7FA), Colors.white]),
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accentColor, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: accentColor.withOpacity(0.14),
              blurRadius: 12,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor.withOpacity(0.15),
                border: Border.all(color: accentColor.withOpacity(0.6)),
              ),
              child: Icon(
                isTrial ? Icons.card_giftcard_rounded : Icons.timer_rounded,
                color: accentColor,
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          planLabel,
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isTrial
                            ? (isTamil ? 'ಉಚಿತ' : 'FREE TRIAL')
                            : (isTamil ? 'ಸಕ್ರಿಯ' : 'ACTIVE'),
                        style: const TextStyle(
                          color: Color(0xFF00E676),
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    countdownText,
                    style: TextStyle(
                      color: AppThemeColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    isTrial
                        ? (isTamil
                            ? 'ಉಚಿತ ಟ್ರಯಲ್ ಉಳಿದ ಸಮಯ (Live Countdown)'
                            : 'Remaining free trial time')
                        : (isTamil
                            ? 'ಉಳಿದಿರುವ ಸಮಯ (Live Countdown)'
                            : 'Remaining subscription time'),
                    style: TextStyle(color: AppThemeColors.textSecondary, fontSize: 11),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: _openPaymentPage,
              style: TextButton.styleFrom(
                backgroundColor: accentColor.withOpacity(0.14),
                foregroundColor: accentColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              child: Text(
                isTrial
                    ? (isTamil ? 'ಅಪ್‌ಗ್ರೇಡ್' : 'Upgrade')
                    : (isTamil ? 'ವಿಸ್ತರಿಸಿ' : 'Extend'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    // Case 3: Unpaid / Expired — Subscribe Now Banner
    return InkWell(
      onTap: _openPaymentPage,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDarkMode
                ? [const Color(0xFF2B1205), const Color(0xFF1A0F1E)]
                : [const Color(0xFFFFF7ED), const Color(0xFFFEF2F2)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFF9800), width: 1.6),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF9800).withOpacity(0.18),
              blurRadius: 12,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFF9800).withOpacity(0.18),
                border: Border.all(color: const Color(0xFFFF9800).withOpacity(0.6)),
              ),
              child: const Icon(Icons.lock_outline_rounded, color: Color(0xFFFF9800), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isTamil ? 'Auto-Clicker ಲಾಕ್ ಆಗಿದೆ' : 'Subscription Required',
                    style: TextStyle(
                      color: AppThemeColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isTamil
                        ? 'ಮುಂದುವರಿಸಲು Daily ₹9 (24 ಗಂಟೆ) ಅಥವಾ Weekly ₹49 (7 ದಿನಗಳು) ಆಯ್ಕೆಮಾಡಿ'
                        : 'Unlock now • Daily ₹9 (24h) or Weekly ₹49 (7 days)',
                    style: TextStyle(color: AppThemeColors.textSecondary, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _openPaymentPage,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF9800),
                foregroundColor: Colors.black,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                isTamil ? 'Subscribe' : 'Subscribe Now',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final activeCount = _appEnabled.values.where((v) => v).length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF0B1426) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF00E5FF).withOpacity(0.4),
          width: 1.2,
        ),
        boxShadow: isDarkMode
            ? [
                BoxShadow(
                  color: const Color(0xFF00E5FF).withOpacity(0.08),
                  blurRadius: 10,
                  spreadRadius: 1,
                )
              ]
            : null,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF00E5FF).withOpacity(0.12),
              border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.6), width: 1.5),
            ),
            child: const Icon(Icons.settings_suggest_rounded, color: Color(0xFF00E5FF), size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Smart Automator',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppThemeColors.textPrimary,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Optimized Clicking Companion',
                  style: TextStyle(fontSize: 11.5, color: AppThemeColors.textSecondary),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF142442),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFF00E5FF),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$activeCount Active',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF00E5FF),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBankingModeCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF051C10) : const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF00E676), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00E676).withOpacity(0.12),
            blurRadius: 10,
            spreadRadius: 1,
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF00E676).withOpacity(0.15),
              border: Border.all(color: const Color(0xFF00E676).withOpacity(0.5)),
            ),
            child: const Icon(Icons.account_balance, color: Color(0xFF00E676), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Accessibility Setting OFF/ON',
                  style: TextStyle(
                    color: Color(0xFF00E676),
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  !_serviceActive
                      ? 'Accessibility is turned off. Banking apps will open without warnings.'
                      : (isTamil ? 'ಬ್ಯಾಂಕ್ ಆ್ಯಪ್‌ಗಳನ್ನು ತೆರೆಯುವ ಮೊದಲು ಆಫ್ ಮಾಡಿ' : 'Tap to turn off accessibility for banking apps'),
                  style: TextStyle(
                    color: isDarkMode ? Colors.white70 : const Color(0xFF166534),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (!_serviceActive)
            const Icon(Icons.check_circle, color: Color(0xFF00E676), size: 26)
          else
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00E676),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: _disableAccessibilityForBanking,
              child: Text(
                isTamil ? 'ಆಫ್ ಮಾಡಿ' : 'Turn Off',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _checkAdbStatus() async {
    try {
      final res = await _channel.invokeMethod<Map>('getAdbStatus');
      if (res != null && mounted) {
        setState(() {
          _isAdbConnected = res['isConnected'] == true;
          _adbConnectPort = (res['connectPort'] as int?) ?? -1;
          _isTcpip5555 = res['isTcpip5555'] == true;
          if (res['hasSecureSettings'] != null) {
            _hasSecureSettingsPermission = res['hasSecureSettings'] == true;
          }
          if (res['olaDevBypassEnabled'] != null) {
            _olaDevBypassEnabled = res['olaDevBypassEnabled'] == true;
          }
        });
        await _enforceAdbForOlaUber();
      }
    } catch (_) {}
  }

  Future<void> _enforceAdbForOlaUber() async {
    if (_isAdbConnected) return;

    final List<String> disabledApps = [];
    for (final id in ['ola', 'uber']) {
      if (_appEnabled[id] == true) {
        disabledApps.add(id == 'ola' ? 'OLA' : 'Uber');
        await _setAppEnabled(id, false);
      }
    }

    if (disabledApps.isNotEmpty && mounted) {
      _showSnack(
        isTamil
            ? '⚠️ Wi-Fi ADB ಸಂಪರ್ಕ ಕಡಿತಗೊಂಡಿರುವುದರಿಂದ ${disabledApps.join(" & ")} ಸುರಕ್ಷತೆಗಾಗಿ OFF ಮಾಡಲಾಗಿದೆ.'
            : '⚠️ Wi-Fi ADB disconnected. ${disabledApps.join(" & ")} turned OFF for safety.',
      );
    }
  }

  void _showAdbRequiredDialog(AppInfo app) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppThemeColors.dialogBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.wifi_off_rounded, color: Color(0xFFFF9800), size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isTamil
                    ? '${app.name} ಗೆ Wi-Fi ADB ಅಗತ್ಯವಿದೆ'
                    : 'Wi-Fi ADB Required for ${app.name}',
                style: TextStyle(
                  color: AppThemeColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          isTamil
              ? '${app.name} ಸರಿಯಾಗಿ ಕಾರ್ಯನಿರ್ವಹಿಸಲು Wi-Fi ADB ಸಂಪರ್ಕ ಖಂಡಿತವಾಗಿ ಅಗತ್ಯವಿದೆ. ಮೊದಲು ADB Setup ಮಾಡಿ ಮತ್ತೆ ಇದನ್ನು ON ಮಾಡಿ.'
              : '${app.name} requires an active Wi-Fi ADB connection to work properly. Please complete the ADB Setup first.',
          style: TextStyle(
            color: AppThemeColors.textSecondary,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Cancel'), style: const TextStyle(color: Colors.white54)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00E5FF),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.settings_ethernet_rounded, size: 16),
            label: Text(
              isTamil ? 'ADB Setup ತೆರೆಯಿರಿ' : 'Open ADB Setup',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AdbSetupPage()),
              );
              await _checkAdbStatus();
              await _checkOlaDevBypassStatus();
              await _checkSetupSummary();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _checkOlaDevBypassStatus() async {
    try {
      final res = await _channel.invokeMethod<Map>('getOlaDevBypassStatus');
      if (res != null && mounted) {
        setState(() {
          _olaDevBypassEnabled = res['isBypassEnabled'] == true;
          _isDevOptionsActive = res['isDevOptionsActive'] == true;
          _hasSecureSettingsPermission = res['hasPermission'] == true;
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleOlaDevBypass(bool val) async {
    try {
      final res = await _channel.invokeMethod<Map>('setOlaDevBypass', {'enabled': val});
      final bool ok = res?['success'] == true;
      final String msg = (res?['message'] ?? (val ? 'Ola Developer Options Bypass Activated' : 'Developer Options Restored')).toString();
      final String reasonCode = (res?['reasonCode'] ?? 'NONE').toString();
      final String manufacturer = (res?['manufacturer'] ?? '').toString();
      final String shellError = (res?['shellError'] ?? '').toString();

      await _checkOlaDevBypassStatus();
      await _checkAdbStatus();
      if (!mounted) return;

      if (ok) {
        _showSnack(msg);
      } else if (reasonCode == 'XIAOMI_SECURITY_RESTRICTION' || reasonCode == 'OEM_RESTRICTION') {
        await showDevBypassRestrictionDialog(
          context,
          _channel,
          reasonCode: reasonCode,
          manufacturer: manufacturer,
          shellError: shellError,
        );
      } else {
        _showSnack(msg);
      }
    } catch (e) {
      _showSnack('Error: $e');
    }
  }

  void _showAdbPairingDialog() {
    final pairingPortCtrl = TextEditingController();
    final pairingCodeCtrl = TextEditingController();
    final connectPortCtrl = TextEditingController(text: _adbConnectPort > 0 ? '$_adbConnectPort' : '');
    bool isPairing = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppThemeColors.dialogBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.wifi_tethering, color: Color(0xFF2196F3), size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isTamil ? 'WiFi ADB ಸೆಟಪ್' : 'WiFi ADB Setup',
                  style: TextStyle(
                    color: AppThemeColors.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDarkMode ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isDarkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTamil ? '📖 ಸರಳ ಹಂತಗಳು (Steps):' : '📖 Simple Steps:',
                        style: TextStyle(
                          color: isDarkMode ? Colors.white : const Color(0xFF0F172A),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isTamil
                            ? '1️⃣ Phone Settings ➔ Developer Options ➔ Wireless Debugging ಆನ್ ಮಾಡಿ.\n'
                              '2️⃣ "Pair device with pairing code" ಟ್ಯಾಪ್ ಮಾಡಿ (Keep in Split-screen).\n'
                              '3️⃣ ಪಾಪ್-ಅಪ್‌ನಲ್ಲಿರುವ 5-ಅಂಕಿಯ Pairing Port & 6-ಅಂಕಿಯ Code ನಮೂದಿಸಿ.\n'
                              '4️⃣ ಪಾಪ್-ಅಪ್ ಹೊರಗೆ ಪರದೆಯ ಮೇಲೆ ತೋರಿಸುವ 5-ಅಂಕಿಯ Main Port ನಮೂದಿಸಿ.\n'
                              '💡 ಈಗಾಗಲೇ Settings ನಲ್ಲಿ Sikkithu "Paired devices" ನಲ್ಲಿದ್ದರೆ, Main Port ಮಾತ್ರ ನೀಡಿ "Connect Only" ಒತ್ತಿದರೆ ಸಾಕು!'
                            : '1️⃣ Open Settings ➔ Developer Options ➔ Wireless Debugging.\n'
                              '2️⃣ Tap "Pair device with pairing code" (use Split-screen).\n'
                              '3️⃣ Enter 5-digit Pairing Port & 6-digit Code from popup.\n'
                              '4️⃣ Enter 5-digit Main Port from outside popup on main screen.\n'
                              '💡 If already paired in Settings, just enter Main Port and tap "Connect Only"!',
                        style: TextStyle(
                          color: isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                          fontSize: 11,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: pairingPortCtrl,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: isTamil ? 'Pairing Port (ಉದಾ: 38491)' : 'Pairing Port (e.g. 38491)',
                    labelStyle: TextStyle(color: AppThemeColors.textSecondary, fontSize: 12),
                    hintText: '38491',
                    hintStyle: TextStyle(color: AppThemeColors.textMuted, fontSize: 12),
                    prefixIcon: const Icon(Icons.numbers, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pairingCodeCtrl,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: isTamil ? '6-Digit Pairing Code (ಉದಾ: 481923)' : '6-Digit Pairing Code (e.g. 481923)',
                    labelStyle: TextStyle(color: AppThemeColors.textSecondary, fontSize: 12),
                    hintText: '481923',
                    hintStyle: TextStyle(color: AppThemeColors.textMuted, fontSize: 12),
                    prefixIcon: const Icon(Icons.password, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: connectPortCtrl,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: isTamil ? 'Main Connect Port (ಉದಾ: 41235)' : 'Main Connect Port (e.g. 41235)',
                    labelStyle: TextStyle(color: AppThemeColors.textSecondary, fontSize: 12),
                    hintText: '41235',
                    hintStyle: TextStyle(color: AppThemeColors.textMuted, fontSize: 12),
                    prefixIcon: const Icon(Icons.lan, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                if (_isAdbConnected) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00C853).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF00C853).withOpacity(0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle, color: Color(0xFF00C853), size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isTamil ? 'ಸಂಪರ್ಕ ಸಕ್ರಿಯವಾಗಿದೆ (Port: $_adbConnectPort)' : 'ADB is active on Port: $_adbConnectPort',
                            style: const TextStyle(color: Color(0xFF00C853), fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: _olaDevBypassEnabled
                        ? (isDarkMode ? const Color(0xFF0F2618) : const Color(0xFFF0FDF4))
                        : (isDarkMode ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _olaDevBypassEnabled ? const Color(0xFF00C853).withOpacity(0.5) : Colors.grey.withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.security,
                        color: _olaDevBypassEnabled ? const Color(0xFF00C853) : Colors.grey,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isTamil ? 'Ola Dev Options ಮರೆಮಾಡುವಿಕೆ' : 'Ola Dev Options Bypass',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: AppThemeColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              isTamil ? 'Ola "Disable developer options" ಬರದಂತೆ ತಡೆಯುತ್ತದೆ' : 'Prevents Ola "Disable developer options" popup',
                              style: TextStyle(fontSize: 10, color: AppThemeColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _olaDevBypassEnabled,
                        activeColor: const Color(0xFF00C853),
                        onChanged: (v) async {
                          await _toggleOlaDevBypass(v);
                          setDialogState(() {});
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (_isAdbConnected)
              TextButton.icon(
                icon: const Icon(Icons.touch_app, size: 16, color: Color(0xFF2196F3)),
                label: Text(
                  isTamil ? 'ಟಚ್ ಟೆಸ್ಟ್' : 'Test Tap',
                  style: const TextStyle(color: Color(0xFF2196F3), fontWeight: FontWeight.bold),
                ),
                onPressed: () async {
                  final ok = await _channel.invokeMethod<bool>('testAdbTap', {'x': 500.0, 'y': 1000.0});
                  _showSnack(ok == true ? '✅ Hardware tap sent!' : 'Tap failed - check port');
                },
              ),
            if (_showDisconnectAdbButton && _isAdbConnected)
              TextButton(
                onPressed: () async {
                  await _channel.invokeMethod('disconnectAdb');
                  await _checkAdbStatus();
                  await _checkOlaDevBypassStatus();
                  Navigator.pop(ctx);
                  _showSnack('WiFi ADB Disconnected');
                },
                child: Text(isTamil ? 'ಸಂಪರ್ಕ ಕಡಿತಗೊಳಿಸಿ' : 'Disconnect', style: const TextStyle(color: Colors.redAccent)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(isTamil ? 'ಮುಚ್ಚಿ' : 'Close', style: TextStyle(color: AppThemeColors.textSecondary)),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF2196F3),
                side: const BorderSide(color: Color(0xFF2196F3)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: isPairing
                  ? null
                  : () async {
                      final cPort = int.tryParse(connectPortCtrl.text.trim()) ?? 0;
                      if (cPort <= 0) {
                        _showSnack(isTamil ? 'ದಯವಿಟ್ಟು Main Connect Port ನಮೂದಿಸಿ (Settings ಪರದೆಯಲ್ಲಿದೆ)' : 'Please enter Main Connect Port (shown on Settings screen)');
                        return;
                      }
                      setDialogState(() => isPairing = true);
                      try {
                        final res = await _channel.invokeMethod<Map>('connectAdbOnly', {'connectPort': cPort});
                        setDialogState(() => isPairing = false);
                        await _checkAdbStatus();
                        final isSuccess = res?['success'] == true;
                        if (isSuccess) {
                          Navigator.pop(ctx);
                        }
                        _showSnack(res?['message']?.toString() ?? (isSuccess ? 'Connected!' : 'Connect failed'));
                      } catch (e) {
                        setDialogState(() => isPairing = false);
                        _showSnack('Connect failed: $e');
                      }
                    },
              child: Text(isTamil ? 'ಸಂಪರ್ಕ ಮಾತ್ರ' : 'Connect Only', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFCC00),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: isPairing
                  ? null
                  : () async {
                      final pPort = int.tryParse(pairingPortCtrl.text.trim()) ?? 0;
                      final code = pairingCodeCtrl.text.trim();
                      final cPort = int.tryParse(connectPortCtrl.text.trim()) ?? pPort;

                      if (pPort <= 0 || cPort <= 0) {
                        _showSnack('Please enter a valid Port number');
                        return;
                      }

                      if (pPort == cPort) {
                        _showSnack(isTamil ? '⚠️ Pairing Port ಮತ್ತು Main Port ಬೇರೆ ಬೇರೆಯಾಗಿರಬೇಕು!' : '⚠️ Pairing Port & Main Port must be different!');
                        return;
                      }

                      setDialogState(() => isPairing = true);
                      try {
                        final res = await _channel.invokeMethod<Map>('pairAdb', {
                          'pairingPort': pPort,
                          'pairingCode': code,
                          'connectPort': cPort,
                        });
                        setDialogState(() => isPairing = false);
                        await _checkAdbStatus();
                        final isSuccess = res?['success'] == true;
                        if (isSuccess) {
                          Navigator.pop(ctx);
                        }
                        _showSnack(res?['message']?.toString() ?? (isSuccess ? 'Pairing complete!' : 'Pairing failed'));
                      } catch (e) {
                        setDialogState(() => isPairing = false);
                        _showSnack('Pairing failed: $e');
                      }
                    },
              child: isPairing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : Text(isTamil ? 'Pair ಮಾಡಿ ಸಂಪರ್ಕಿಸಿ' : 'Pair & Connect', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdbWirelessCard() {
    final bool isConnected = _isAdbConnected;

    Future<void> openAdbSetup() async {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AdbSetupPage()),
      );
      await _checkAdbStatus();
      await _checkOlaDevBypassStatus();
    }

    return InkWell(
      onTap: openAdbSetup,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF0B1426) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFF00E5FF).withValues(alpha: 0.35),
            width: 1.2,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF00E5FF).withValues(alpha: 0.12),
              ),
              child: const Icon(Icons.wifi, color: Color(0xFF00E5FF), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Flexible(
                        child: Text(
                          'WIFI ADB SETUP Page',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isConnected) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00E676).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _isTcpip5555 ? 'PORT 5555' : 'WI-FI ONLY',
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF00E676),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isConnected
                        ? (_isTcpip5555
                            ? 'Connected (Offline Ready • Port 5555)'
                            : 'Connected (Wi-Fi Only • Keep Wi-Fi ON)')
                        : 'Pair to bypass verification check',
                    style: TextStyle(
                      fontSize: 11,
                      color: isConnected
                          ? const Color(0xFF00E676)
                          : const Color(0xFF8FA0B8),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00E5FF),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              onPressed: openAdbSetup,
              child: Text(
                isConnected ? (isTamil ? 'ವಿವರ' : 'Manage') : 'Open',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Developer Feature Note: HUD Floating Icon Card - Preserved for future developer enablement.
  // To re-enable in UI, simply add `_buildHUDToggleCard(),` and `const SizedBox(height: 16),` back into build().
  Widget _buildHUDToggleCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF0D1B2A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF00E5FF).withOpacity(0.3) : const Color(0xFFE2E4E8),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFF00E5FF).withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.layers, color: Color(0xFF00E5FF), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('Floating Icon'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppThemeColors.textPrimary,
                  ),
                ),
                Text(
                  t('Display status over other apps'),
                  style: TextStyle(fontSize: 11, color: AppThemeColors.textSecondary),
                ),
              ],
            ),
          ),
          Switch(
            value: _isHUDEnabled,
            onChanged: _setHUDEnabled,
            activeColor: Colors.white,
            activeTrackColor: const Color(0xFF00BCD4),
            inactiveThumbColor: isDarkMode ? const Color(0xFF888888) : const Color(0xFF9E9E9E),
            inactiveTrackColor: isDarkMode ? const Color(0xFF2A2A2A) : const Color(0xFFD1D5DB),
          ),
        ],
      ),
    );
  }

  Widget _buildAutoDeclineCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF0D1B2A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _autoDeclineEnabled
              ? const Color(0xFFEF4444).withValues(alpha: 0.5)
              : (isDarkMode ? const Color(0xFF00E5FF).withValues(alpha: 0.3) : const Color(0xFFE2E4E8)),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.close_rounded, color: Color(0xFFEF4444), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isTamil ? 'ಸ್ವಯಂ ನಿರಾಕರಣೆ (Auto Decline)' : 'Auto Decline',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppThemeColors.textPrimary,
                  ),
                ),
                Text(
                  isTamil
                      ? 'ಹೊಂದಿಕೆಯಾಗದ ರೈಡ್‌ಗಳನ್ನು ಸ್ವಯಂಚಾಲಿತವಾಗಿ ನಿರಾಕರಿಸುತ್ತದೆ'
                      : 'Automatically dismiss unmatched rides',
                  style: TextStyle(fontSize: 11, color: AppThemeColors.textSecondary),
                ),
              ],
            ),
          ),
          Switch(
            value: _autoDeclineEnabled,
            onChanged: _setAutoDeclineEnabled,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFFEF4444),
            inactiveThumbColor: isDarkMode ? const Color(0xFF888888) : const Color(0xFF9E9E9E),
            inactiveTrackColor: isDarkMode ? const Color(0xFF2A2A2A) : const Color(0xFFD1D5DB),
          ),
        ],
      ),
    );
  }

  Widget _buildProfilesCard() {
    final activeProfiles = _profiles.where((p) => p.isActive).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF0D1527) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: activeProfiles.isNotEmpty
              ? const Color(0xFF00E5FF).withOpacity(0.6)
              : const Color(0xFF00E5FF).withOpacity(0.25),
          width: activeProfiles.isNotEmpty ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: const Color(0xFF00E5FF).withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.gps_fixed, color: Color(0xFF00E5FF), size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  ' GO To Location (Profiles)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppThemeColors.textPrimary,
                  ),
                ),
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.tune, size: 15),
                label: const Text(
                  'Manage locations',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDarkMode ? const Color(0xFF3D2E8F) : const Color(0xFF5C4AC7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                onPressed: _openLocationProfilesPage,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (activeProfiles.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00E5FF).withOpacity(0.4),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Text(
                'Active Zones (${activeProfiles.length})',
                style: const TextStyle(
                  color: Color(0xFF031B2A),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 10),
            ...activeProfiles.map((p) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDarkMode ? const Color(0xFF0A1628) : const Color(0xFFF0FDFF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: const Color(0xFF00BCD4).withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.location_on, size: 14, color: Color(0xFF00E5FF)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppThemeColors.textPrimary,
                              ),
                            ),
                            Text(
                              p.locations,
                              style: TextStyle(fontSize: 11, color: AppThemeColors.textSecondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.check, size: 16, color: Color(0xFF00E5FF)),
                    ],
                  ),
                )),
            const SizedBox(height: 4),
            Text(
              'Automated filters will restrict search criteria only to matches in active zones.',
              style: TextStyle(fontSize: 11, color: AppThemeColors.textMuted, fontStyle: FontStyle.italic),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF0A1628) : const Color(0xFFF0FDFF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.25)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Color(0xFF00E5FF), size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t('No Location Profile Active'),
                          style: TextStyle(
                            color: isDarkMode ? Colors.white : const Color(0xFF0D47A1),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          t('Tap to manage profiles or use Smart Fare'),
                          style: TextStyle(
                            color: isDarkMode ? const Color(0xFF90CAF9) : const Color(0xFF1565C0),
                            fontSize: 11,
                          ),
                        ),
                      ],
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

  // ── Matching Filter Dashboard (Applies to all ride hailing apps) ─────
  Widget _buildGlobalFilterCard() {
    final isSmartFareOn = _smartFareModeEnabled.values.any((v) => v);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF070F1E) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF00E5FF).withOpacity(0.4),
          width: 1.2,
        ),
        boxShadow: isDarkMode
            ? [
                BoxShadow(
                  color: const Color(0xFF00E5FF).withOpacity(0.08),
                  blurRadius: 10,
                  spreadRadius: 1,
                )
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: const Color(0xFF00E5FF).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.display_settings_rounded, color: Color(0xFF00E5FF), size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Matching Filter Dashboard',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppThemeColors.textPrimary,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Unified multi-platform filter system',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppThemeColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Card 1: Min / Max Pickup ──
          _buildFilterRangeCard(
            label: 'Min / Max Pickup:',
            startVal: _globalPickupRange.start.toStringAsFixed(1),
            endVal: _globalPickupRange.end.toStringAsFixed(1),
            unit: 'KM',
            borderColor: const Color(0xFF00E5FF),
            slider: SliderTheme(
              data: SliderThemeData(
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                trackHeight: 3,
                activeTrackColor: const Color(0xFF00E5FF),
                thumbColor: const Color(0xFF00E5FF),
                inactiveTrackColor: isDarkMode ? Colors.white12 : const Color(0xFFCBD5E1),
              ),
              child: RangeSlider(
                values: _globalPickupRange,
                min: 0.0,
                max: 5.0,
                divisions: 50,
                labels: RangeLabels(
                  '${_globalPickupRange.start.toStringAsFixed(1)} KM',
                  '${_globalPickupRange.end.toStringAsFixed(1)} KM',
                ),
                onChanged: (vals) => setState(() {
                  _globalPickupRange = vals;
                  _hasUnsavedGlobalFilters = true;
                }),
              ),
            ),
          ),

          // ── Card 2: Trip Distance Range ──
          _buildFilterRangeCard(
            label: 'Trip Distance Range:',
            startVal: _globalDropRange.start.toStringAsFixed(1),
            endVal: _globalDropRange.end.toStringAsFixed(1),
            unit: 'KM',
            borderColor: const Color(0xFF00B0FF),
            slider: SliderTheme(
              data: SliderThemeData(
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                trackHeight: 3,
                activeTrackColor: const Color(0xFF00B0FF),
                thumbColor: const Color(0xFF00B0FF),
                inactiveTrackColor: isDarkMode ? Colors.white12 : const Color(0xFFCBD5E1),
              ),
              child: RangeSlider(
                values: _globalDropRange,
                min: 0.0,
                max: 100.0,
                divisions: 100,
                labels: RangeLabels(
                  '${_globalDropRange.start.toStringAsFixed(1)} KM',
                  '${_globalDropRange.end.toStringAsFixed(1)} KM',
                ),
                onChanged: (vals) => setState(() {
                  _globalDropRange = vals;
                  _hasUnsavedGlobalFilters = true;
                }),
              ),
            ),
          ),

          // ── Card 3: Estimated Fare Range ──
          _buildFilterRangeCard(
            label: 'Estimated Fare Range:',
            startVal: '₹${_globalPriceRange.start.toStringAsFixed(0)}',
            endVal: '₹${_globalPriceRange.end.toStringAsFixed(0)}',
            unit: '',
            borderColor: const Color(0xFF7C4DFF),
            slider: SliderTheme(
              data: SliderThemeData(
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                trackHeight: 3,
                activeTrackColor: const Color(0xFF7C4DFF),
                thumbColor: const Color(0xFFB388FF),
                inactiveTrackColor: isDarkMode ? Colors.white12 : const Color(0xFFCBD5E1),
              ),
              child: RangeSlider(
                values: _globalPriceRange,
                min: 0.0,
                max: 2000.0,
                divisions: 200,
                labels: RangeLabels(
                  '₹${_globalPriceRange.start.toStringAsFixed(0)}',
                  '₹${_globalPriceRange.end.toStringAsFixed(0)}',
                ),
                onChanged: (vals) => setState(() {
                  _globalPriceRange = vals;
                  _hasUnsavedGlobalFilters = true;
                }),
              ),
            ),
          ),

          const SizedBox(height: 4),

          // ── Card 4: Matching Filter ON/OFF ──
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isDarkMode ? const Color(0xFF081426) : const Color(0xFFE0F7FA),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSmartFareOn
                    ? const Color(0xFF00E5FF)
                    : const Color(0xFF00E5FF).withOpacity(0.35),
                width: 1.2,
              ),
              boxShadow: isSmartFareOn && isDarkMode
                  ? [
                      BoxShadow(
                        color: const Color(0xFF00E5FF).withOpacity(0.15),
                        blurRadius: 8,
                      )
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00E5FF).withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.price_check_rounded,
                    color: Color(0xFF00E5FF),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Matching Filter ON/OFF',
                        style: TextStyle(
                          color: AppThemeColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Accept by KM & Price only — no drop location name needed',
                        style: TextStyle(
                          color: isDarkMode ? const Color(0xFF8FA0B8) : const Color(0xFF334155),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: isSmartFareOn,
                  onChanged: (val) {
                    if (val) {
                      final hasActiveProfile = _profiles.any((p) => p.isActive);
                      if (hasActiveProfile) {
                        _showSmartFareConflictDialog();
                        return;
                      }
                    }
                    for (final app in kApps) {
                      if (app.id != 'zomato') {
                        _setSmartFareMode(app.id, val);
                      }
                    }
                  },
                  activeColor: const Color(0xFF00E5FF),
                  activeTrackColor: const Color(0xFF00E5FF).withOpacity(0.4),
                  inactiveThumbColor: isDarkMode ? const Color(0xFF2B3352) : const Color(0xFF9CA3AF),
                  inactiveTrackColor: isDarkMode ? const Color(0xFF141C33) : const Color(0xFFE2E8F0),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ── Card 5: Avoid Drop Locations (Matching Filter Mode) ──
          Opacity(
            opacity: isSmartFareOn ? 1.0 : 0.65,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF081426) : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _avoidDropEnabled && isSmartFareOn
                      ? const Color(0xFFEF4444)
                      : const Color(0xFFEF4444).withValues(alpha: 0.35),
                  width: 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.location_off_rounded,
                          color: Color(0xFFEF4444),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isTamil
                                  ? 'ತಪ್ಪಿಸಬೇಕಾದ Drop ಸ್ಥಳಗಳು'
                                  : 'Avoid Drop Locations',
                              style: TextStyle(
                                color: isDarkMode ? Colors.white : const Color(0xFF1E293B),
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              !isSmartFareOn
                                  ? (isTamil
                                      ? 'ಇದನ್ನು ಬಳಸಲು ಮೊದಲು Matching Filter ಅನ್ನು ON ಮಾಡಿ'
                                      : 'Enable Matching Filter first to use this')
                                  : (isTamil
                                      ? 'Matching Filter ON ಆಗಿರುವಾಗ ಈ ಸ್ಥಳಗಳನ್ನು ತಪ್ಪಿಸುತ್ತದೆ'
                                      : 'Block specific drop areas in Matching Filter mode'),
                              style: TextStyle(
                                color: isDarkMode ? const Color(0xFF8FA0B8) : const Color(0xFF64748B),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: isSmartFareOn && _avoidDropEnabled,
                        onChanged: (val) {
                          if (!isSmartFareOn) {
                            ScaffoldMessenger.of(context).hideCurrentSnackBar();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isTamil
                                      ? 'Avoid Drop Locations ಬಳಸಲು ಮೊದಲು Matching Filter ಅನ್ನು ON ಮಾಡಿ'
                                      : 'Enable Matching Filter first to use Avoid Drop Locations',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                duration: const Duration(seconds: 2),
                                backgroundColor: const Color(0xFFEF4444),
                              ),
                            );
                            return;
                          }
                          setState(() => _avoidDropEnabled = val);
                          _saveAvoidDropSettings();
                        },
                        activeThumbColor: Colors.white,
                        activeTrackColor: const Color(0xFFEF4444),
                        inactiveThumbColor: isDarkMode ? const Color(0xFF2B3352) : const Color(0xFF9CA3AF),
                        inactiveTrackColor: isDarkMode ? const Color(0xFF141C33) : const Color(0xFFE2E8F0),
                      ),
                    ],
                  ),
                  if (isSmartFareOn && _avoidDropEnabled) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _avoidDropController,
                          style: TextStyle(
                            color: isDarkMode ? Colors.white : const Color(0xFF1E293B),
                            fontSize: 13,
                          ),
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _addAvoidDropLocation(),
                          decoration: InputDecoration(
                            hintText: isTamil
                                ? 'Drop ಸ್ಥಳವನ್ನು ಟೈಪ್ ಮಾಡಿ (ಉದಾ. Electronic City)'
                                : 'Enter drop area to avoid (e.g. Electronic City)',
                            hintStyle: TextStyle(
                              color: isDarkMode ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                              fontSize: 12,
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            filled: true,
                            fillColor: isDarkMode ? const Color(0xFF0F1E36) : Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDarkMode ? const Color(0xFF1E3A5F) : const Color(0xFFE2E8F0),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDarkMode ? const Color(0xFF1E3A5F) : const Color(0xFFE2E8F0),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFFEF4444)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _addAvoidDropLocation,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEF4444),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          minimumSize: const Size(0, 38),
                        ),
                        child: Text(
                          isTamil ? 'ಸೇರಿಸಿ' : 'Add',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  if (_avoidDropLocations.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _avoidDropLocations.map((loc) {
                        return Chip(
                          label: Text(
                            loc,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: isDarkMode ? Colors.white : const Color(0xFF991B1B),
                            ),
                          ),
                          deleteIcon: Icon(
                            Icons.close,
                            size: 15,
                            color: isDarkMode ? Colors.red.shade300 : const Color(0xFFDC2626),
                          ),
                          onDeleted: () => _removeAvoidDropLocation(loc),
                          backgroundColor: isDarkMode
                              ? const Color(0xFF7F1D1D).withValues(alpha: 0.45)
                              : const Color(0xFFFEE2E2),
                          side: BorderSide(
                            color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                          ),
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ],
            ),
          ),
          ),

          if (_hasUnsavedGlobalFilters) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.save, size: 16, color: Colors.black),
                label: Text(
                  isTamil ? 'ಉಳಿಸಿ (ಬದಲಾವಣೆಗಳಿವೆ)' : 'SAVE FILTERS FOR ALL APPS',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E5FF),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () async {
                  await _saveGlobalFilters();
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterRangeCard({
    required String label,
    required String startVal,
    required String endVal,
    required String unit,
    required Color borderColor,
    required Widget slider,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF081426) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: borderColor.withOpacity(0.7),
          width: 1.2,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: AppThemeColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Row(
                children: [
                  _buildFilterValueBox(startVal, borderColor),
                  const SizedBox(width: 8),
                  _buildFilterValueBox(endVal, borderColor),
                  if (unit.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Text(
                      unit,
                      style: TextStyle(
                        color: AppThemeColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          slider,
        ],
      ),
    );
  }

  Widget _buildFilterValueBox(String value, Color accentColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF0C1930) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accentColor.withOpacity(0.8), width: 1.2),
      ),
      child: Text(
        value,
        style: TextStyle(
          color: AppThemeColors.textPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ── Overall Status Card ───────────────────────────────────────────────────



  Widget _buildOverallStatusCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppThemeColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppThemeColors.cardBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text('$_totalAccepted',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: isDarkMode ? const Color(0xFFFFCC00) : const Color(0xFFD97706),
                        )),
                    Text(t('Accepted'), style: TextStyle(fontSize: 11, color: AppThemeColors.textSecondary)),
                  ],
                ),
              ),
              Container(width: 1, height: 40, color: AppThemeColors.cardBorder),
              Expanded(
                child: Column(
                  children: [
                    Text('$_totalSkipped',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: isDarkMode ? Colors.redAccent : const Color(0xFFDC2626),
                        )),
                    Text(t('Skipped'), style: TextStyle(fontSize: 11, color: AppThemeColors.textSecondary)),
                  ],
                ),
              ),
              Container(width: 1, height: 40, color: AppThemeColors.cardBorder),
              Expanded(
                child: Column(
                  children: [
                    Text('₹${_dailyEarnings.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: isDarkMode ? Colors.greenAccent : const Color(0xFF16A34A),
                        )),
                    Text(isTamil ? 'ಇಂದಿನ ಗಳಿಕೆ' : "Today's Earning", style: TextStyle(fontSize: 11, color: AppThemeColors.textSecondary)),
                    Text('Total: ₹${_totalEarnings.toStringAsFixed(0)}', style: TextStyle(fontSize: 9, color: AppThemeColors.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: AppThemeColors.cardBorder, height: 1),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(isTamil ? 'ಚಟುವಟಿಕೆ ಸಾರಾಂಶ' : 'Activity Summary',
                        style: TextStyle(fontSize: 11, color: AppThemeColors.textSecondary)),
                    const SizedBox(height: 2),
                    Text(
                      _lastActivity,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppThemeColors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(t('Status'), style: TextStyle(fontSize: 11, color: AppThemeColors.textSecondary)),
                    const SizedBox(height: 2),
                    Text(
                      _serviceActive ? t('Active') : 'Inactive',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: _serviceActive
                            ? (isDarkMode ? const Color(0xFF00C853) : const Color(0xFF15803D))
                            : (isDarkMode ? Colors.redAccent : const Color(0xFFDC2626)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }





  Widget _buildLastActivityCard() {
    final hasDetails = _lastRideDetails != null;

    final String status = hasDetails ? (_lastRideDetails!['status'] ?? 'WAITING').toString() : 'WAITING';
    final bool isAccepted = status == 'ACCEPTED';
    final bool isSkipped = status == 'SKIPPED';
    final bool isDetected = status == 'DETECTED';

    final Color statusColor = isAccepted
        ? const Color(0xFF00C853)
        : (isSkipped
            ? const Color(0xFFE53935)
            : (isDetected ? const Color(0xFFFF9800) : Colors.grey));

    final String statusBadgeText = isAccepted
        ? (isTamil ? 'ಸ್ವೀಕರಿಸಲಾಗಿದೆ' : 'ACCEPTED')
        : (isSkipped
            ? (isTamil ? 'ಬಿಡಲಾಗಿದೆ' : 'SKIPPED')
            : (isDetected ? (isTamil ? 'ರೈಡ್ ಬಂದಿದೆ' : 'INCOMING') : (isTamil ? 'ಕಾಯುತ್ತಿದೆ' : 'WAITING')));

    final int ts = hasDetails ? ((_lastRideDetails!['timestamp'] as num?)?.toInt() ?? 0) : 0;
    String timeStr = '';
    if (ts > 0) {
      final dt = DateTime.fromMillisecondsSinceEpoch(ts);
      final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final ampm = dt.hour >= 12 ? 'PM' : 'AM';
      timeStr = '${h.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
    }

    final String appName = hasDetails ? (_lastRideDetails!['appName'] ?? '').toString() : '';
    final String rawPickup = hasDetails ? (_lastRideDetails!['pickupLocation'] ?? '').toString().trim() : '';
    final String rawDrop = hasDetails
        ? (_lastRideDetails!['dropLocation'] ?? _lastRideDetails!['location'] ?? '').toString().trim()
        : '';
    final double pickupKm = hasDetails ? ((_lastRideDetails!['pickupKm'] as num?)?.toDouble() ?? -1.0) : -1.0;
    final double dropKm = hasDetails ? ((_lastRideDetails!['dropKm'] as num?)?.toDouble() ?? -1.0) : -1.0;
    final double fare = hasDetails ? ((_lastRideDetails!['fare'] as num?)?.toDouble() ?? -1.0) : -1.0;
    final double tip = hasDetails ? ((_lastRideDetails!['tip'] as num?)?.toDouble() ?? -1.0) : -1.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppThemeColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasDetails ? statusColor.withOpacity(0.5) : AppThemeColors.cardBorder,
          width: hasDetails ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isAccepted
                      ? Icons.check_circle_rounded
                      : (isSkipped ? Icons.cancel_rounded : (isDetected ? Icons.radar_rounded : Icons.hourglass_top_rounded)),
                  color: statusColor,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isTamil ? 'ಕೊನೆಯ ರೈಡ್ ಚಟುವಟಿಕೆ (Last Activity)' : 'Last Ride Activity',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppThemeColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: statusColor.withOpacity(0.4)),
                ),
                child: Text(
                  statusBadgeText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: AppThemeColors.cardBorder, height: 1),
          const SizedBox(height: 12),

          if (!hasDetails) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isTamil
                          ? 'ರೈಡ್‌ಗಾಗಿ ಕಾಯುತ್ತಿದೆ... (Rapido, OLA, Uber)'
                          : 'Waiting for ride requests... (Listening on Rapido, OLA, Uber)',
                      style: TextStyle(fontSize: 12, color: AppThemeColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Row(
              children: [
                if (appName.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: isDarkMode ? const Color(0xFF2A2A2A) : const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      appName,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppThemeColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (timeStr.isNotEmpty)
                  Text(
                    timeStr,
                    style: TextStyle(fontSize: 11, color: AppThemeColors.textMuted),
                  ),
                const Spacer(),
                if (fare > 0)
                  Text(
                    '₹${fare.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDarkMode ? Colors.greenAccent : const Color(0xFF16A34A),
                    ),
                  ),
                if (tip > 0) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '+₹${tip.toStringAsFixed(0)} Tip',
                      style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.blue),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),

            if (rawPickup.isNotEmpty || pickupKm >= 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.trip_origin, size: 14, color: Color(0xFF00C853)),
                    const SizedBox(width: 8),
                    Text(
                      isTamil ? 'ಪಿಕಪ್: ' : 'Pickup: ',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppThemeColors.textSecondary),
                    ),
                    Expanded(
                      child: Text(
                        rawPickup.isNotEmpty
                            ? (pickupKm >= 0 ? '$rawPickup (${pickupKm.toStringAsFixed(1)} km)' : rawPickup)
                            : (pickupKm >= 0 ? '${pickupKm.toStringAsFixed(1)} km' : 'N/A'),
                        style: TextStyle(fontSize: 12, color: AppThemeColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on, size: 14, color: Colors.redAccent),
                const SizedBox(width: 8),
                Text(
                  isTamil ? 'ಡ್ರಾಪ್: ' : 'Drop: ',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppThemeColors.textSecondary),
                ),
                Expanded(
                  child: Text(
                    rawDrop.isNotEmpty
                        ? (dropKm >= 0 ? '$rawDrop (${dropKm.toStringAsFixed(1)} km)' : rawDrop)
                        : (dropKm >= 0 ? '${dropKm.toStringAsFixed(1)} km' : 'N/A'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppThemeColors.textPrimary),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => _switchToTab(1),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isTamil ? 'ಎಲ್ಲಾ ರೈಡ್ ಇತಿಹಾಸ ನೋಡಿ' : 'View Full Ride History',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2196F3)),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward_ios, size: 10, color: Color(0xFF2196F3)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccessibilityToggleCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF0D1B2A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _serviceActive
              ? const Color(0xFF00E676).withValues(alpha: 0.45)
              : (isDarkMode ? const Color(0xFFFF1744).withValues(alpha: 0.45) : const Color(0xFFE2E4E8)),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: (_serviceActive ? const Color(0xFF00E676) : const Color(0xFFFF1744)).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.accessibility_new_rounded,
              color: _serviceActive ? const Color(0xFF00E676) : const Color(0xFFFF1744),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isTamil ? 'Accessibility Service' : 'Accessibility Service',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppThemeColors.textPrimary,
                  ),
                ),
                Text(
                  _serviceActive
                      ? (isTamil ? 'ಸಕ್ರಿಯವಾಗಿದೆ (Direct Toggle ಸಿದ್ಧ)' : 'Active • One-tap ON/OFF enabled')
                      : (isTamil ? 'ಆಫ್ ಆಗಿದೆ • ಇಲ್ಲಿಯೇ ON ಮಾಡಿ' : 'Off • Tap switch to enable directly'),
                  style: TextStyle(fontSize: 11, color: AppThemeColors.textSecondary),
                ),
              ],
            ),
          ),
          Switch(
            value: _serviceActive,
            onChanged: _setAccessibilityEnabled,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFF00C853),
            inactiveThumbColor: isDarkMode ? const Color(0xFF888888) : const Color(0xFF9E9E9E),
            inactiveTrackColor: isDarkMode ? const Color(0xFF2A2A2A) : const Color(0xFFD1D5DB),
          ),
        ],
      ),
    );
  }

  Widget _buildAccessibilityWarningCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF22090C) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFF1744), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF1744).withOpacity(0.15),
            blurRadius: 10,
            spreadRadius: 1,
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.warning_rounded, color: Color(0xFFFF1744), size: 26),
              SizedBox(width: 10),
              Text(
                'Accessibility Service Required',
                style: TextStyle(
                  color: Color(0xFFFF1744),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _buildStepBadge('1'),
                        const SizedBox(width: 4),
                        Text('Open Settings', style: TextStyle(color: isDarkMode ? Colors.white70 : const Color(0xFF334155), fontSize: 10)),
                        const SizedBox(width: 4),
                        Icon(Icons.arrow_forward, size: 10, color: isDarkMode ? Colors.white38 : const Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        _buildStepBadge('2'),
                        const SizedBox(width: 4),
                        Text('Installed App', style: TextStyle(color: isDarkMode ? Colors.white70 : const Color(0xFF334155), fontSize: 10)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _buildStepBadge('3'),
                        const SizedBox(width: 4),
                        Text('Sikkithu', style: TextStyle(color: isDarkMode ? Colors.white70 : const Color(0xFF334155), fontSize: 10)),
                        const SizedBox(width: 4),
                        Icon(Icons.arrow_forward, size: 10, color: isDarkMode ? Colors.white38 : const Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        _buildStepBadge('4'),
                        const SizedBox(width: 4),
                        Text('Enable', style: TextStyle(color: isDarkMode ? Colors.white70 : const Color(0xFF334155), fontSize: 10)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                icon: const Icon(Icons.settings, size: 14, color: Colors.black),
                label: const Text(
                  'Open Accessibility\nSettings',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E5FF),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                onPressed: _openAccessibilitySettings,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepBadge(String num) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.white12 : const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        num,
        style: TextStyle(
          color: isDarkMode ? Colors.white : const Color(0xFF991B1B),
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ── Individual App Card ───────────────────────────────────────────────────



  Widget _buildAppIcon(AppInfo app) {
    if (app.id == 'rapido') {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFF0A1528),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.5)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Icon(Icons.electric_rickshaw, color: Color(0xFF00E5FF), size: 28),
            Positioned(
              bottom: 6,
              left: 10,
              child: Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: Color(0xFFFF4081),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              bottom: 6,
              right: 10,
              child: Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: Color(0xFFFF4081),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      );
    } else if (app.id == 'uber') {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF141F33),
          border: Border.all(color: Colors.white24, width: 1.5),
        ),
        child: Center(
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Center(
              child: Container(
                width: 8,
                height: 8,
                color: const Color(0xFF141F33),
              ),
            ),
          ),
        ),
      );
    } else if (app.id == 'ola') {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF081426),
          border: Border.all(color: const Color(0xFF00E5FF), width: 2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00E5FF).withOpacity(0.4),
              blurRadius: 8,
            ),
          ],
        ),
        child: Center(
          child: Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(
              color: Color(0xFFFFD600),
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
    } else if (app.id == 'porter') {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: const Color(0xFF0A1B3D),
          border: Border.all(color: const Color(0xFF2962FF), width: 1.8),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2962FF).withValues(alpha: 0.35),
              blurRadius: 8,
            ),
          ],
        ),
        child: const Center(
          child: Icon(
            Icons.local_shipping_rounded,
            color: Color(0xFF60A5FA),
            size: 24,
          ),
        ),
      );
    } else if (app.id == 'nammayatri') {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: isDarkMode ? const Color(0xFF0A2616) : const Color(0xFFECFDF5),
          border: Border.all(
            color: isDarkMode ? const Color(0xFF22C55E) : const Color(0xFF16A34A),
            width: 1.8,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF16A34A).withValues(alpha: isDarkMode ? 0.35 : 0.18),
              blurRadius: 8,
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.local_taxi_rounded,
              color: isDarkMode ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
              size: 23,
            ),
            const Positioned(
              top: 7,
              right: 7,
              child: SizedBox(
                width: 7,
                height: 7,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFFFACC15),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Text(app.emoji, style: const TextStyle(fontSize: 28));
  }

  Widget _buildAppCard(AppInfo app) {

    final isEnabled = _appEnabled[app.id] ?? false;
    // New Cyan/Navy tech theme
    final activeBorderColor = const Color(0xFF00E5FF);
    final inactiveBorderColor = isDarkMode ? const Color(0xFF00E5FF).withOpacity(0.4) : const Color(0xFFCBD5E1);
    final cardBg = isDarkMode ? const Color(0xFF081224) : Colors.white;
    final effectivePrimaryColor = const Color(0xFF00E5FF);



    Widget cardContent = AnimatedContainer(

      duration: const Duration(milliseconds: 300),

      decoration: BoxDecoration(

        color: cardBg,

        borderRadius: BorderRadius.circular(18),

        border: Border.all(

          color: isEnabled ? activeBorderColor : inactiveBorderColor,

          width: 1.5,

        ),

        boxShadow: isDarkMode
            ? [BoxShadow(color: isEnabled ? activeBorderColor.withOpacity(0.2) : const Color(0xFF00E5FF).withOpacity(0.06), blurRadius: 10, spreadRadius: 1)]
            : null,

      ),

      child: Column(

        children: [

          // ── Header row ──

          Padding(

            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),

            child: Row(

              children: [

                _buildAppIcon(app),

                const SizedBox(width: 14),

                Expanded(

                  child: Column(

                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [

                      Text(app.name,

                          style: TextStyle(

                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppThemeColors.textPrimary,
                              letterSpacing: 0.3)),

                      const SizedBox(height: 2),

                      Text(
                        !app.isAvailable
                            ? 'COMING SOON'
                            : (isEnabled ? 'ACTIVE' : 'INACTIVE'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.6,
                          color: !app.isAvailable
                              ? Colors.redAccent
                              : (isEnabled
                                  ? const Color(0xFF00E5FF)
                                  : (isDarkMode ? const Color(0xFF5B6E8C) : const Color(0xFF9CA3AF))),
                        ),
                      ),
                      if (app.isAvailable &&
                          (app.id == 'ola' || app.id == 'uber') &&
                          !_isAdbConnected)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            isTamil ? '⚠️ Wi-Fi ADB ಅಗತ್ಯವಿದೆ' : '⚠️ Wi-Fi ADB Required',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFFF9800),
                            ),
                          ),
                        ),

                    ],

                  ),

                ),

                // Enable toggle

                Switch(

                  value: isEnabled,

                  onChanged: !app.isAvailable ? null : (val) async {

                    if (val) {
                      if (!_hasActiveAccess) {
                        _showSnack(
                          isTamil
                              ? 'Auto-Clicker ಬಳಸಲು ಮೊದಲು Subscribe ಮಾಡಿ!'
                              : 'Please subscribe first to unlock Auto-Clicker!',
                        );
                        _openPaymentPage();
                        return;
                      }
                      if (!_serviceActive) {
                        _showSnack('First enable Accessibility Service!');
                        return;
                      }
                      if (app.id == 'ola' || app.id == 'uber') {
                        await _checkAdbStatus();
                        if (!mounted) return;
                        if (!_isAdbConnected) {
                          _showAdbRequiredDialog(app);
                          return;
                        }
                      }
                      _showAppEnableConfirmationDialog(app);
                      return;
                    }

                    _setAppEnabled(app.id, val);

                  },

                  activeColor: const Color(0xFF00E5FF),

                  activeTrackColor: const Color(0xFF00E5FF).withOpacity(0.4),

                  inactiveThumbColor: isDarkMode ? const Color(0xFF2B3352) : const Color(0xFF9CA3AF),

                  inactiveTrackColor: isDarkMode ? const Color(0xFF141C33) : const Color(0xFFE2E8F0),

                ),

              ],

            ),

          ),



          if (!app.isAvailable)

            Container(

              width: double.infinity,

              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),

              decoration: BoxDecoration(

                color: Colors.redAccent.withOpacity(0.1),

              ),

              child: const Text(

                'Uber auto-accept is temporarily unavailable. We are working on bringing this feature in a future update.',

                style: TextStyle(color: Colors.redAccent, fontSize: 12, fontStyle: FontStyle.italic),

                textAlign: TextAlign.center,

              ),

            ),





          // ── Rapido Accept Speed Selector (0ms, 1ms, 10ms, 50ms) ──
          if (app.id == 'rapido' && app.isAvailable)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDarkMode ? const Color(0xFF0F1B33) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDarkMode ? const Color(0xFF1E355B) : const Color(0xFFE2E8F0),
                    width: 1.2,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.speed_rounded,
                          color: Color(0xFFFFCC00),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isTamil ? 'ಕ್ಲಿಕ್ ವೇಗ (Accept Speed)' : 'Accept Click Speed',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppThemeColors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: (_rapidoClickDelay == 0 ? const Color(0xFF00E676) : const Color(0xFFFFCC00)).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: (_rapidoClickDelay == 0 ? const Color(0xFF00E676) : const Color(0xFFFFCC00)).withValues(alpha: 0.45),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            _rapidoClickDelay == 0 ? '0 ms ⚡ 3x' : '$_rapidoClickDelay ms · 3x',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _rapidoClickDelay == 0 ? const Color(0xFF00E676) : const Color(0xFFFFCC00),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // 4 Speed Option Buttons (0ms, 1ms, 10ms, 50ms)
                    Row(
                      children: [
                        _buildSpeedOption(
                          delayMs: 0,
                          label: '0 ms',
                          tag: isTamil ? 'ಅತಿ ವೇಗ' : 'Ultra fast',
                          icon: Icons.bolt_rounded,
                        ),
                        const SizedBox(width: 6),
                        _buildSpeedOption(
                          delayMs: 1,
                          label: '1 ms',
                          tag: isTamil ? 'fast' : 'Fast',
                          icon: Icons.flash_on_rounded,
                        ),
                        const SizedBox(width: 6),
                        _buildSpeedOption(
                          delayMs: 10,
                          label: '10 ms',
                          tag: isTamil ? 'ಸುರಕ್ಷಿತ' : 'Safe click',
                          icon: Icons.shield_outlined,
                        ),
                        const SizedBox(width: 6),
                        _buildSpeedOption(
                          delayMs: 50,
                          label: '50 ms',
                          tag: isTamil ? 'ವೀಕ್ಷಿಸಿ' : 'View trip',
                          icon: Icons.visibility_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Dynamic description of selected speed
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: isDarkMode ? const Color(0xFF070D18) : const Color(0xFFEDF2F7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _rapidoClickDelay == 0
                            ? (isTamil
                                ? '🚀 0 ms: ವಿಳಂಬವಿಲ್ಲದ ಅತಿ ವೇಗದ ತಕ್ಷಣದ 3x ಕ್ಲಿಕ್ (Zero Delay Turbo)'
                                : '🚀 0 ms: Zero-delay instant 3x rapid click trigger (Fastest)')
                            : _rapidoClickDelay == 1
                                ? (isTamil
                                    ? '⚡ 1 ms: ರಾತ್ರಿ ಸಮಯಕ್ಕಾಗಿ ಅತಿ ವೇಗದ 3x ಸ್ವೀಕಾರ (Night time)'
                                    : '⚡ 1 ms: Ultra fast 3x accept (Best for Night Time)')
                                : _rapidoClickDelay == 10
                                    ? (isTamil
                                        ? '🛡️ 10 ms: ಸುರಕ್ಷಿತ ಅತಿ ವೇಗದ 3x ಸ್ವೀಕಾರ (Safe clicking)'
                                        : '🛡️ 10 ms: Fast & safe 3x clicking')
                                    : (isTamil
                                        ? '👁️ 50 ms: ರೈಡ್ ವಿವರಗಳನ್ನು ನೋಡಿ 3x ಕ್ಲಿಕ್ ಸ್ವೀಕರಿಸಬಹುದು (Default)'
                                        : '👁️ 50 ms: View trip details before 3x rapid accept (Default)'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _rapidoClickDelay == 0
                              ? const Color(0xFF00E676)
                              : (_rapidoClickDelay == 1
                                  ? const Color(0xFFFFCC00)
                                  : (_rapidoClickDelay == 10
                                      ? const Color(0xFF00E5FF)
                                      : (isDarkMode ? Colors.white70 : const Color(0xFF4B5563)))),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // ── Ola Developer Options Bypass Card ──
          if (app.id == 'ola' && app.isAvailable)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: isDarkMode ? const Color(0xFF051C10) : const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF00E676),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00E676).withOpacity(0.12),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.shield,
                      color: Color(0xFF00E676),
                      size: 26,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Dev Options Bypass',
                                style: TextStyle(
                                  color: AppThemeColors.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00E676).withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  _olaDevBypassEnabled ? 'ACTIVE' : 'OFF',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.bold,
                                    color: _olaDevBypassEnabled
                                        ? (isDarkMode ? const Color(0xFF00E676) : const Color(0xFF15803D))
                                        : (isDarkMode ? Colors.grey : const Color(0xFF475569)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _olaDevBypassEnabled
                                ? '✓ Ola developer options block dialog is bypassed'
                                : (isTamil ? 'Ola ದಲ್ಲಿ ಬ್ಲಾಕ್ ಬರದಂತೆ ತಡೆಯಲು ಇದನ್ನು ಆನ್ ಮಾಡಿ' : 'Enable to bypass Ola blocking developer options dialog'),
                            style: TextStyle(
                              color: isDarkMode ? Colors.white70 : const Color(0xFF334155),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _olaDevBypassEnabled,
                      onChanged: (val) {
                        _toggleOlaDevBypass(val);
                      },
                      activeColor: const Color(0xFF00E676),
                      activeTrackColor: const Color(0xFF00E676).withOpacity(0.4),
                      inactiveThumbColor: isDarkMode ? const Color(0xFF2B3352) : const Color(0xFF9CA3AF),
                      inactiveTrackColor: isDarkMode ? const Color(0xFF141C33) : const Color(0xFFE2E8F0),
                    ),
                  ],
                ),
              ),
            ),

          // ── Zomato Simple Info Box ──
          if (app.id == 'zomato')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isEnabled
                      ? (isDarkMode ? const Color(0xFF2A0C0E) : const Color(0xFFFFF1F2))
                      : (isDarkMode ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6)),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isEnabled
                        ? const Color(0xFFE23744).withOpacity(0.5)
                        : (isDarkMode ? Colors.white12 : const Color(0xFFE5E7EB)),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.swipe_right_rounded, color: Color(0xFFE23744), size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isTamil
                            ? 'Zomato ನಲ್ಲಿ "Swipe to accept" ಬಟನ್ ಬಂದ ತಕ್ಷಣ ಸ್ವಯಂಚಾಲಿತವಾಗಿ Swipe ಮಾಡಿ ಆರ್ಡರ್ ಸ್ವೀಕರಿಸುತ್ತದೆ.'
                            : 'Automatically swipes to accept when "Swipe to accept" appears in Zomato.',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDarkMode ? Colors.white70 : const Color(0xFF374151),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),





          // ── Accept button info ──

          if (isEnabled)

            Container(

              width: double.infinity,

              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),

              decoration: BoxDecoration(

                color: app.primaryColor.withOpacity(0.08),

                borderRadius: const BorderRadius.only(

                  bottomLeft: Radius.circular(16),

                  bottomRight: Radius.circular(16),

                ),

              ),

              child: Text(
                app.id == 'zomato'
                    ? (isTamil ? '⚡ Zomato ಆರ್ಡರ್ ಬಂದಾಗ ಸ್ವಯಂಚಾಲಿತವಾಗಿ Swipe to Accept ಆಗುತ್ತದೆ' : '⚡ Automatically executes Swipe to Accept when order arrives')
                    : (app.id == 'porter'
                        ? (isTamil ? '⚡ Porter ರೈಡ್ ಬಂದ ತಕ್ಷಣ Left-to-Right Swipe ಆಗುತ್ತದೆ' : '⚡ Auto-swipes Left-to-Right immediately on "Accept in Xs" slider')
                        : (app.id == 'nammayatri'
                            ? (isTamil ? '⚡ Namma Yatri ರೈಡ್ ಬಂದಾಗ ಸ್ವಯಂಚಾಲಿತವಾಗಿ Accept ಆಗುತ್ತದೆ' : '⚡ Auto-clicks green "Accept" button when ride matches')
                            : '🤖 Auto-clicks: ${app.acceptButtonName}')),

                style: TextStyle(
                  fontSize: 11,
                  color: isDarkMode
                      ? effectivePrimaryColor.withOpacity(0.8)
                      : (app.id == 'rapido'
                          ? const Color(0xFFB45309)
                          : (app.id == 'nammayatri' ? const Color(0xFF15803D) : effectivePrimaryColor)),
                  fontWeight: FontWeight.w600,
                ),

              ),

            ),

        ],

      ),

    );



    if (!app.isAvailable) {

      return Opacity(

        opacity: 0.6,

        child: IgnorePointer(child: cardContent),

      );

    }

    return cardContent;

  }

  Widget _buildSpeedOption({
    required int delayMs,
    required String label,
    required String tag,
    required IconData icon,
  }) {
    final isSelected = _rapidoClickDelay == delayMs;
    final primaryColor = delayMs == 0 ? const Color(0xFF00E676) : const Color(0xFFFFCC00);

    return Expanded(
      child: GestureDetector(
        onTap: () => _setRapidoClickDelay(delayMs),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(
            color: isSelected
                ? primaryColor.withValues(alpha: 0.18)
                : (isDarkMode ? const Color(0xFF081224) : Colors.white),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? primaryColor
                  : (isDarkMode ? const Color(0xFF1E355B) : const Color(0xFFCBD5E1)),
              width: isSelected ? 1.8 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: primaryColor.withValues(alpha: 0.25),
                      blurRadius: 6,
                      spreadRadius: 1,
                    )
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 12,
                    color: isSelected ? primaryColor : (isDarkMode ? Colors.white60 : Colors.black54),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? primaryColor : AppThemeColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                tag,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: isSelected
                      ? (isDarkMode ? Colors.white : Colors.black87)
                      : (isDarkMode ? Colors.white38 : Colors.black45),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }



  // ── Snackbar ──────────────────────────────────────────────────────────────



  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: TextStyle(color: AppThemeColors.textPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
      backgroundColor: isDarkMode ? const Color(0xFF2C2C2E) : const Color(0xFF333333),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      duration: const Duration(seconds: 3),
    ));
  }

}

Future<void> showDevBypassRestrictionDialog(
  BuildContext context,
  MethodChannel channel, {
  required String reasonCode,
  String manufacturer = '',
  String shellError = '',
}) async {
  final bool isXiaomi = reasonCode == 'XIAOMI_SECURITY_RESTRICTION';
  final String brandLabel = manufacturer.isNotEmpty ? manufacturer : 'Android';

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppThemeColors.dialogBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: const Color(0xFFFF9800).withValues(alpha: 0.6)),
      ),
      title: Row(
        children: [
          const Icon(Icons.security_rounded, color: Color(0xFFFF9800), size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isXiaomi
                  ? (isTamil
                      ? 'Redmi / Xiaomi ಭದ್ರತಾ ನಿರ್ಬಂಧ'
                      : 'Xiaomi / Redmi Security Setting Required')
                  : (isTamil
                      ? 'Developer Options ಮರೆಮಾಡಲು ಸಾಧ್ಯವಾಗಲಿಲ್ಲ'
                      : 'Cannot Hide Developer Options Automatically'),
              style: TextStyle(
                color: AppThemeColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 15.5,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isXiaomi
                  ? (isTamil
                      ? 'ನಿಮ್ಮ $brandLabel (MIUI / HyperOS) ಫೋನಿನಲ್ಲಿ ಭದ್ರತಾ ಕಾರಣದಿಂದಾಗಿ Developer Options ಸ್ವಯಂಚಾಲಿತವಾಗಿ ಮರೆಯಾಗಿಲ್ಲ.\n\nಸರಿಪಡಿಸುವ ಹಂತಗಳು:\n1. ಕೆಳಗಿನ "Developer Options ತೆರೆಯಿರಿ" ಬಟನ್ ಒತ್ತಿರಿ.\n2. ಒಳಗೆ "USB debugging (Security settings)" (ಅಥವಾ "Allow granting permissions and simulating input via USB debugging") ಅನ್ನು ON ಮಾಡಿ.\n3. ನಂತರ Sikkithu ಗೆ ಹಿಂತಿರುಗಿ ಮತ್ತೆ Dev Options Bypass ಆನ್ ಮಾಡಿ.\n\nಗಮನಿಸಿ: ನಿಮ್ಮ ROM ನಿರಂತರವಾಗಿ ತಡೆದರೆ, OLA ಬಳಸುವಾಗ Developer Options ಅನ್ನು ಕೈಯಾರೆ OFF ಮಾಡಬಹುದು.'
                      : 'Your $brandLabel (MIUI / HyperOS) device blocked automatic hiding of Developer Options.\n\nHow to fix:\n1. Tap "Open Developer Options" below.\n2. Find and turn ON "USB debugging (Security settings)" (allow granting permissions & modifying settings).\n3. Return to Sikkithu and toggle Dev Options Bypass ON again.\n\nNote: If your ROM still restricts this, you can toggle Developer Options OFF manually before opening OLA.')
                  : (isTamil
                      ? 'ನಿಮ್ಮ $brandLabel ಫೋನಿನ OS ಭದ್ರತಾ ನೀತಿಯು ADB ಮೂಲಕ Developer Options ಅನ್ನು ಸ್ವಯಂಚಾಲಿತವಾಗಿ ಮರೆಮಾಡುವುದನ್ನು ತಡೆಯುತ್ತದೆ.\n\nಕೆಳಗಿನ "Developer Options ತೆರೆಯಿರಿ" ಬಟನ್ ಒತ್ತಿ, OLA ಬಳಸುವಾಗ ಅಗತ್ಯವಿದ್ದರೆ ಕೈಯಾರೆ OFF ಮಾಡಿ.'
                      : 'Your $brandLabel device OS security policy prevented hiding Developer Options automatically.\n\nTap "Open Developer Options" below to toggle it manually when using OLA.'),
              style: TextStyle(
                color: AppThemeColors.textSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
            if (shellError.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  shellError,
                  style: const TextStyle(color: Color(0xFFFFB74D), fontSize: 10.5),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(
            isTamil ? 'ಮುಚ್ಚಿ' : 'Close',
            style: TextStyle(color: AppThemeColors.textSecondary),
          ),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFF9800),
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          icon: const Icon(Icons.developer_mode_rounded, size: 17),
          label: Text(
            isTamil ? 'Developer Options ತೆರೆಯಿರಿ' : 'Open Developer Options',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
          ),
          onPressed: () {
            Navigator.pop(ctx);
            channel.invokeMethod('openDeveloperOptions');
          },
        ),
      ],
    ),
  );
}



// ─────────────────────────────────────────────────────────────────────────────

// Ride History Page

// ─────────────────────────────────────────────────────────────────────────────



enum DataFilter { all, withData, withoutData }



class RideHistoryPage extends StatefulWidget {
  final bool isEmbeddedTab;

  const RideHistoryPage({super.key, this.isEmbeddedTab = false});



  @override

  State<RideHistoryPage> createState() => _RideHistoryPageState();

}



class _RideHistoryPageState extends State<RideHistoryPage> {

  List<dynamic> _history = [];

  bool _loading = true;

  bool _showDebugFilter = kDebugMode;

  int _titleTapCount = 0;

  DateTime? _lastTitleTapTime;

  DataFilter _currentFilter = kDebugMode ? DataFilter.all : DataFilter.withData;

  void refreshHistory() => _loadHistory();

  void _handleTitleTap() {
    final now = DateTime.now();
    if (_lastTitleTapTime == null ||
        now.difference(_lastTitleTapTime!) > const Duration(seconds: 2)) {
      _titleTapCount = 1;
    } else {
      _titleTapCount++;
    }
    _lastTitleTapTime = now;

    if (_titleTapCount >= 5) {
      _titleTapCount = 0;
      _lastTitleTapTime = null;
      setState(() {
        _showDebugFilter = !_showDebugFilter;
        if (!_showDebugFilter) {
          _currentFilter = DataFilter.withData;
        }
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _showDebugFilter
                ? (isTamil ? '🛠️ Debug Filter ಸಕ್ರಿಯಗೊಳಿಸಲಾಗಿದೆ' : '🛠️ Debug Filter Enabled')
                : (isTamil ? 'Debug Filter ಮರೆಮಾಡಲಾಗಿದೆ' : 'Debug Filter Hidden'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          duration: const Duration(seconds: 2),
          backgroundColor: _showDebugFilter ? const Color(0xFF2563EB) : const Color(0xFF334155),
        ),
      );
    }
  }



  final ScrollController _historyScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _historyScrollController.dispose();
    super.dispose();
  }



  Future<void> _loadHistory() async {

    try {

      final String result = await _channel.invokeMethod('getRideHistory') ?? '[]';

      setState(() {

        _history = jsonDecode(result);

        _history = _history.reversed.toList();

        _loading = false;

      });

    } catch (e) {

      setState(() {

        _loading = false;

      });

    }

  }



  Future<void> _confirmClearHistory() async {

    final confirmed = await showDialog<bool>(

      context: context,

      builder: (ctx) => AlertDialog(

        backgroundColor: AppThemeColors.dialogBg,

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

        title: Row(

          children: [

            const Icon(Icons.delete_sweep, color: Colors.redAccent),

            const SizedBox(width: 8),

            Text(

              isTamil ? 'ಇತಿಹಾಸವನ್ನು ಅಳಿಸಬೇಕೇ?' : 'Clear History?',

              style: TextStyle(color: AppThemeColors.textPrimary, fontWeight: FontWeight.bold),

            ),

          ],

        ),

        content: Text(

          isTamil

              ? 'ಎಲ್ಲಾ ರೈಡ್ ಇತಿಹಾಸ ಮತ್ತು ಗಳಿಕೆಯ ವಿವರಗಳನ್ನು ಅಳಿಸಲಾಗುತ್ತದೆ. ಮುಂದುವರಿಸಬೇಕೇ?'

              : 'All saved ride history and earnings will be cleared. Continue?',

          style: const TextStyle(color: Colors.white70),

        ),

        actions: [

          TextButton(

            onPressed: () => Navigator.pop(ctx, false),

            child: Text(isTamil ? 'ರದ್ದು' : 'Cancel', style: TextStyle(color: AppThemeColors.textSecondary)),

          ),

          ElevatedButton(

            style: ElevatedButton.styleFrom(

              backgroundColor: Colors.redAccent,

              foregroundColor: Colors.white,

            ),

            onPressed: () => Navigator.pop(ctx, true),

            child: Text(isTamil ? 'ಅಳಿಸಿ' : 'Clear', style: const TextStyle(fontWeight: FontWeight.bold)),

          ),

        ],

      ),

    );



    if (confirmed == true) {

      try {

        await _channel.invokeMethod('clearRideHistory');

        setState(() {

          _history = [];

        });

        if (mounted) {

          ScaffoldMessenger.of(context).showSnackBar(

            SnackBar(

              content: Text(isTamil ? 'ರೈಡ್ ಇತಿಹಾಸ ಅಳಿಸಲಾಗಿದೆ!' : 'Ride history cleared successfully!'),

              backgroundColor: Colors.green,

            ),

          );

        }

      } catch (e) {

        if (mounted) {

          ScaffoldMessenger.of(context).showSnackBar(

            SnackBar(content: Text('Failed: $e'), backgroundColor: Colors.red),

          );

        }

      }

    }

  }



  Widget _buildSummaryCard(int trips, double earnings, String period) {

    String label = period;

    if (period == 'daily') {

      label = isTamil ? 'ಇಂದು' : 'Today';

    } else if (period == 'weekly') {

      label = isTamil ? 'ಈ ವಾರ' : 'This Week';

    } else if (period == 'monthly') {

      label = isTamil ? 'ಈ ತಿಂಗಳು' : 'This Month';

    } else {

      label = isTamil ? 'ಒಟ್ಟು' : 'All Time';

    }



    return Container(

      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),

      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(

        color: const Color(0xFF1E1E1E),

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: const Color(0xFF2E2E2E)),

      ),

      child: Row(

        mainAxisAlignment: MainAxisAlignment.spaceAround,

        children: [

          Column(

            children: [

              Text(

                '$trips',

                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFFFFCC00)),

              ),

              const SizedBox(height: 2),

              Text(

                '$label Trips',

                style: const TextStyle(fontSize: 11, color: Colors.white54),

              ),

            ],

          ),

          Container(width: 1, height: 40, color: const Color(0xFF333333)),

          Column(

            children: [

              Text(

                '₹${earnings.toStringAsFixed(0)}',

                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.greenAccent),

              ),

              const SizedBox(height: 2),

              Text(

                '$label Earnings',

                style: const TextStyle(fontSize: 11, color: Colors.white54),

              ),

            ],

          ),

        ],

      ),

    );

  }



  bool _isRideDataValid(dynamic item) {
    if (item == null) return false;

    final appName = (item['appName'] ?? '').toString().toLowerCase();

    // Zomato food delivery exception
    if (appName.contains('zomato')) {
      final loc = (item['dropLocation'] ?? item['location'] ?? '').toString().trim();
      return loc.isNotEmpty && loc != 'Data not received';
    }

    // 1. Numeric validations (No -1 / N/A)
    final double fare = (item['fare'] as num?)?.toDouble() ?? -1.0;
    final double pickupKm = (item['pickupKm'] as num?)?.toDouble() ?? -1.0;
    final double dropKm = (item['dropKm'] as num?)?.toDouble() ?? -1.0;

    if (fare <= 0) return false; // Must have positive fare (not 'Data not received')
    if (pickupKm < 0) return false; // Must have valid pickup distance (not 'N/A')
    if (dropKm < 0) return false; // Must have valid drop distance (not 'N/A')

    // 2. Location string validations (No empty / "Data not received" / "TODO")
    final String rawPickupLoc = (item['pickupLocation'] ?? '').toString().trim();
    final String rawDropLoc = (item['dropLocation'] ?? '').toString().trim();
    final String fallbackLoc = (item['location'] ?? '').toString().split('(').first.trim();
    final String dropLoc = rawDropLoc.isNotEmpty ? rawDropLoc : fallbackLoc;

    if (dropLoc.isEmpty ||
        dropLoc == 'Data not received' ||
        dropLoc == 'Smart Fare' ||
        dropLoc.toUpperCase() == 'TODO' ||
        rawPickupLoc.toUpperCase() == 'TODO') {
      return false;
    }

    // For Uber: pickup location must also be successfully extracted
    if (appName.contains('uber')) {
      if (rawPickupLoc.isEmpty || rawPickupLoc == 'Data not received') {
        return false;
      }
    }

    return true;
  }

  Widget _buildPeriodList(String period) {

    final now = DateTime.now();

    final periodRides = _history.where((item) {

      final dt = DateTime.fromMillisecondsSinceEpoch(item['timestamp'] ?? 0);

      if (period == 'daily') {

        return dt.year == now.year && dt.month == now.month && dt.day == now.day;

      } else if (period == 'weekly') {

        final weekAgo = now.subtract(const Duration(days: 7));

        return dt.isAfter(weekAgo);

      } else if (period == 'monthly') {

        return dt.year == now.year && dt.month == now.month;

      }

      return true;

    }).toList();



    final DataFilter effectiveFilter = _showDebugFilter ? _currentFilter : DataFilter.withData;

    final filtered = periodRides.where((item) {
      final bool hasValidData = _isRideDataValid(item);

      if (effectiveFilter == DataFilter.withData && !hasValidData) return false;
      if (effectiveFilter == DataFilter.withoutData && hasValidData) return false;

      return true;
    }).toList();

    final summarySource = effectiveFilter == DataFilter.withData ? filtered : periodRides;

    final acceptedList = summarySource.where((r) => r['status'] == 'ACCEPTED').toList();

    final int acceptedCount = acceptedList.length;

    final double periodEarnings = acceptedList.fold(0.0, (sum, r) {

      final double fare = (r['fare'] as num?)?.toDouble() ?? 0.0;

      final double tip = (r['tip'] as num?)?.toDouble() ?? 0.0;

      return sum + (fare > 0 ? fare : 0) + (tip > 0 ? tip : 0);

    });



    return Column(

      children: [

        _buildSummaryCard(acceptedCount, periodEarnings, period),

        Expanded(

          child: filtered.isEmpty

              ? Center(

                  child: Text(

                    isTamil ? 'ಯಾವುದೇ ರೈಡ್‌ಗಳಿಲ್ಲ' : 'No rides found',

                    style: const TextStyle(color: Colors.white54),

                  ),

                )

              : ListView.builder(
                  controller: _historyScrollController,
                  primary: false,
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) => _buildRideCard(filtered[index]),
                ),

        ),

      ],

    );

  }



  Widget _buildRideCard(dynamic item) {

    final bool isAccepted = item['status'] == 'ACCEPTED';

    final dt = DateTime.fromMillisecondsSinceEpoch(item['timestamp'] ?? 0);

    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

    final dateStr = '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]}';

    final timeStr = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    final dateTimeStr = '$dateStr • $timeStr';

    final String skipReason = (item['skipReason'] ?? '').toString().trim();

    final bool isAutoDeclined = item['autoDeclined'] == true;



    final appInfo = kApps.firstWhere(

      (a) => a.name == item['appName'],

      orElse: () => const AppInfo(

        id: 'unknown',

        name: 'Unknown',

        emoji: '❓',

        primaryColor: Colors.grey,

        cardColor: Colors.black,

        acceptButtonName: '',

      ),

    );



    final double fare = (item['fare'] ?? -1.0).toDouble();

    final String priceStr = fare >= 0 ? '₹${fare.toStringAsFixed(0)}' : 'Data not received';



    final double tip = (item['tip'] ?? -1.0).toDouble();

    final String tipStr = tip > 0 ? '+ ₹${tip.toStringAsFixed(0)} Tip' : '';



    final double pickupKm = (item['pickupKm'] ?? -1.0).toDouble();

    final String pickupKmStr = pickupKm >= 0 ? '${pickupKm.toStringAsFixed(1)} km' : 'N/A';



    final double dropKm = (item['dropKm'] ?? -1.0).toDouble();

    final String dropKmStr = dropKm >= 0 ? '${dropKm.toStringAsFixed(1)} km' : 'N/A';



    final String rawPickupLoc = (item['pickupLocation'] ?? '').toString().trim();

    final String pickupLocation = rawPickupLoc.isNotEmpty ? rawPickupLoc : 'Data not received';



    final String rawDropLoc = (item['dropLocation'] ?? '').toString().trim();

    final String fallbackLoc = (item['location'] ?? '').toString().split('(').first.trim();

    final String dropLocation = rawDropLoc.isNotEmpty ? rawDropLoc : (fallbackLoc.isNotEmpty ? fallbackLoc : 'Data not received');



    return Container(

      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),

      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(

        color: Colors.white,

        borderRadius: BorderRadius.circular(16),

        boxShadow: [

          BoxShadow(

            color: Colors.black.withOpacity(0.1),

            blurRadius: 10,

            offset: const Offset(0, 4),

          )

        ],

        border: Border.all(

          color: isAccepted ? appInfo.primaryColor : Colors.grey.shade300,

          width: isAccepted ? 2 : 1,

        ),

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          Row(

            mainAxisAlignment: MainAxisAlignment.spaceBetween,

            crossAxisAlignment: CrossAxisAlignment.center,

            children: [

              Row(

                mainAxisSize: MainAxisSize.min,

                children: [

                  Container(

                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),

                    decoration: BoxDecoration(

                      color: const Color(0xFFF0F0F5),

                      borderRadius: BorderRadius.circular(12),

                    ),

                    child: Row(

                      mainAxisSize: MainAxisSize.min,

                      children: [

                        Text(appInfo.emoji, style: const TextStyle(fontSize: 12)),

                        const SizedBox(width: 6),

                        Text(

                          appInfo.name,

                          style: const TextStyle(

                            color: Colors.black87,

                            fontSize: 12,

                            fontWeight: FontWeight.w600,

                          ),

                        ),

                      ],

                    ),

                  ),

                  if (isAutoDeclined) ...[

                    const SizedBox(width: 6),

                    Container(

                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),

                      decoration: BoxDecoration(

                        color: Colors.red.shade50,

                        borderRadius: BorderRadius.circular(8),

                        border: Border.all(color: Colors.red.shade300),

                      ),

                      child: Text(

                        'Auto Declined',

                        style: TextStyle(

                          color: Colors.red.shade700,

                          fontSize: 10,

                          fontWeight: FontWeight.bold,

                        ),

                      ),

                    ),

                  ],

                ],

              ),

              Text(

                dateTimeStr,

                style: TextStyle(

                  color: Colors.grey.shade500,

                  fontSize: 11,

                  fontWeight: FontWeight.w500,

                ),

              ),

            ],

          ),

          const SizedBox(height: 12),

          Row(

            crossAxisAlignment: CrossAxisAlignment.baseline,

            textBaseline: TextBaseline.alphabetic,

            children: [

              Text(

                priceStr,

                style: TextStyle(

                  color: fare >= 0 ? const Color(0xFF1E2026) : Colors.grey.shade500,

                  fontSize: fare >= 0 ? 32 : 18,

                  fontWeight: fare >= 0 ? FontWeight.w900 : FontWeight.w600,

                  letterSpacing: -1,

                ),

              ),

              if (tipStr.isNotEmpty) ...[

                const SizedBox(width: 8),

                Container(

                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),

                  decoration: BoxDecoration(

                    color: Colors.green.shade50,

                    borderRadius: BorderRadius.circular(8),

                    border: Border.all(color: Colors.green.shade200),

                  ),

                  child: Text(

                    tipStr,

                    style: TextStyle(

                      color: Colors.green.shade700,

                      fontSize: 12,

                      fontWeight: FontWeight.bold,

                    ),

                  ),

                ),

              ],

            ],

          ),

          const SizedBox(height: 16),

          Row(

            crossAxisAlignment: CrossAxisAlignment.start,

            children: [

              Column(

                children: [

                  const SizedBox(height: 4),

                  Container(

                    width: 10,

                    height: 10,

                    decoration: const BoxDecoration(

                      color: Color(0xFF1E2026),

                      shape: BoxShape.circle,

                    ),

                  ),

                  Container(

                    width: 1.5,

                    height: 50,

                    color: const Color(0xFF1E2026),

                  ),

                  const Icon(Icons.arrow_drop_down, color: Color(0xFF1E2026), size: 18),

                ],

              ),

              const SizedBox(width: 12),

              Expanded(

                child: Column(

                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [

                    Text(

                      pickupKmStr,

                      style: const TextStyle(

                        color: Color(0xFF1E2026),

                        fontSize: 18,

                        fontWeight: FontWeight.w800,

                      ),

                    ),

                    const SizedBox(height: 2),

                    Text(

                      pickupLocation,

                      style: TextStyle(

                        color: pickupLocation == 'Data not received' ? Colors.red.shade400 : Colors.grey.shade600,

                        fontSize: 13,

                        height: 1.4,

                      ),

                      maxLines: 2,

                      overflow: TextOverflow.ellipsis,

                    ),

                    const SizedBox(height: 16),

                    Text(

                      dropKmStr,

                      style: const TextStyle(

                        color: Color(0xFF1E2026),

                        fontSize: 18,

                        fontWeight: FontWeight.w800,

                      ),

                    ),

                    const SizedBox(height: 2),

                    Text(

                      dropLocation,

                      style: TextStyle(

                        color: dropLocation == 'Data not received' ? Colors.red.shade400 : Colors.grey.shade600,

                        fontSize: 13,

                        height: 1.4,

                      ),

                      maxLines: 3,

                      overflow: TextOverflow.ellipsis,

                    ),

                  ],

                ),

              ),

            ],

          ),

          const SizedBox(height: 20),

          Row(

            children: [

              Container(

                width: 48,

                height: 48,

                decoration: BoxDecoration(

                  shape: BoxShape.circle,

                  border: Border.all(color: Colors.grey.shade300, width: 2),

                ),

                child: const Icon(Icons.remove, color: Color(0xFF1E2026)),

              ),

              const SizedBox(width: 12),

              if (isAccepted || skipReason.isEmpty)

                Expanded(

                  child: Container(

                    height: 48,

                    decoration: BoxDecoration(

                      color: isAccepted ? const Color(0xFFFFCC00) : Colors.grey.shade200,

                      borderRadius: BorderRadius.circular(24),

                    ),

                    alignment: Alignment.center,

                    child: Text(

                      isAccepted ? 'ACCEPTED' : (item['status'] ?? 'DETECTED'),

                      style: TextStyle(

                        color: isAccepted ? const Color(0xFF1E2026) : Colors.grey.shade600,

                        fontSize: 16,

                        fontWeight: FontWeight.bold,

                      ),

                    ),

                  ),

                )

              else

                Expanded(

                  child: Container(

                    constraints: const BoxConstraints(minHeight: 48),

                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),

                    decoration: BoxDecoration(

                      color: Colors.grey.shade100,

                      borderRadius: BorderRadius.circular(24),

                      border: Border.all(color: Colors.grey.shade300),

                    ),

                    child: Row(

                      children: [

                        Container(

                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),

                          decoration: BoxDecoration(

                            color: Colors.grey.shade300,

                            borderRadius: BorderRadius.circular(12),

                          ),

                          child: Text(

                            item['status'] ?? 'SKIPPED',

                            style: TextStyle(

                              color: Colors.grey.shade800,

                              fontSize: 11,

                              fontWeight: FontWeight.bold,

                            ),

                          ),

                        ),

                        const SizedBox(width: 10),

                        Expanded(

                          child: Text(

                            skipReason,

                            style: TextStyle(

                              color: Colors.red.shade700,

                              fontSize: 13,

                              fontWeight: FontWeight.w600,

                              height: 1.3,

                            ),

                            maxLines: 2,

                            overflow: TextOverflow.ellipsis,

                          ),

                        ),

                      ],

                    ),

                  ),

                ),

            ],

          ),

        ],

      ),

    );

  }



  @override

  Widget build(BuildContext context) {

    return DefaultTabController(

      length: 4,

      child: Scaffold(

        appBar: AppBar(
          automaticallyImplyLeading: !widget.isEmbeddedTab,
          leading: widget.isEmbeddedTab
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.pop(context),
                ),
          title: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _handleTitleTap,
            child: Text(
              t('Ride History'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),

          backgroundColor: const Color(0xFF1A1A1A),

          actions: [

            IconButton(
              icon: const Icon(Icons.refresh, color: Color(0xFFFFCC00)),
              tooltip: isTamil ? 'ನವೀಕರಿಸಿ' : 'Refresh',
              onPressed: _loadHistory,
            ),

            IconButton(

              icon: const Icon(Icons.delete_sweep_outlined, color: Colors.redAccent),

              tooltip: isTamil ? 'ಇತಿಹಾಸ ಅಳಿಸಿ' : 'Clear History',

              onPressed: _confirmClearHistory,

            ),

          ],

          bottom: TabBar(

            indicatorColor: const Color(0xFFFFCC00),

            labelColor: const Color(0xFFFFCC00),

            unselectedLabelColor: Colors.white54,

            tabs: [

              Tab(text: isTamil ? 'ಇಂದು' : 'Daily'),

              Tab(text: isTamil ? 'ವಾರ' : 'Weekly'),

              Tab(text: isTamil ? 'ತಿಂಗಳು' : 'Monthly'),

              Tab(text: isTamil ? 'ಎಲ್ಲಾ' : 'All Rides'),

            ],

          ),

        ),

        body: _loading

            ? const Center(child: CircularProgressIndicator())

            : Column(

                children: [

                  if (_showDebugFilter)
                    Padding(

                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),

                      child: SizedBox(

                        width: double.infinity,

                        child: SegmentedButton<DataFilter>(

                          segments: [

                            ButtonSegment(value: DataFilter.all, label: Text(t('All'))),

                            ButtonSegment(value: DataFilter.withData, label: Text(t('Valid Data'))),

                            ButtonSegment(value: DataFilter.withoutData, label: Text('No Data')),

                          ],

                          selected: {_currentFilter},

                          onSelectionChanged: (newSelection) {

                            setState(() {

                              _currentFilter = newSelection.first;

                            });

                          },

                          style: SegmentedButton.styleFrom(

                            backgroundColor: Colors.transparent,

                            selectedBackgroundColor: const Color(0xFFFFCC00),

                            selectedForegroundColor: Colors.black,

                            foregroundColor: Colors.white70,

                            side: const BorderSide(color: Color(0xFF333333)),

                            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),

                          ),

                        ),

                      ),

                    ),

                  Expanded(

                    child: TabBarView(

                      children: [

                        _buildPeriodList('daily'),

                        _buildPeriodList('weekly'),

                        _buildPeriodList('monthly'),

                        _buildPeriodList('all'),

                      ],

                    ),

                  ),

                ],

              ),

      ),

    );

  }

}

