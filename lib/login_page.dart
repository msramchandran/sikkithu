import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:android_id/android_id.dart'; // 🔒 Device Binding
import 'widgets/app_update_dialog.dart';
import 'main.dart'; // To navigate to HomePage

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSavedData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForAppUpdate();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    final savedName = prefs.getString('driverName') ?? '';
    final savedPhone = prefs.getString('driverPhone') ?? prefs.getString('driverId') ?? '';
    if (savedName.isNotEmpty) {
      _nameController.text = savedName;
    }
    if (savedPhone.isNotEmpty && RegExp(r'^\d{10}$').hasMatch(savedPhone)) {
      _phoneController.text = savedPhone;
    }
  }

  String _generateDeviceId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final rnd = Random();
    return String.fromCharCodes(Iterable.generate(16, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
  }

  // 🔒 Device Binding: ANDROID_ID எடு (Reinstall செய்தாலும் மாறாது)
  Future<String> _getDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      const androidIdPlugin = AndroidId();
      final id = await androidIdPlugin.getId();
      if (id != null && id.isNotEmpty) {
        await prefs.setString('deviceId', id);
        return id;
      }
    } catch (e) {
      debugPrint('[DeviceId] AndroidId error: $e');
    }
    // Fallback: SharedPreferences-ல் சேமித்த ID பயன்படுத்து
    String fallback = prefs.getString('deviceId') ?? '';
    if (fallback.isEmpty) {
      fallback = _generateDeviceId();
      await prefs.setString('deviceId', fallback);
    }
    return fallback;
  }

  Future<void> _login() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your Name'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (phone.isEmpty || !RegExp(r'^\d{10}$').hasMatch(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid 10-digit Mobile Number'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();

      // 🔒 Device Binding: ANDROID_ID எடு (random ID அல்ல)
      final deviceId = await _getDeviceId();

      String appVersion = '1.0.0';
      try {
        final info = await PackageInfo.fromPlatform();
        appVersion = info.version;
      } catch (_) {}

      final response = await http.post(
        Uri.parse('http://43.205.135.3:3000/api/sikkithu/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'phone': phone,
          'driver_id': phone, // Mobile Number IS the ID!
          'device_id': deviceId,
          'app_version': appVersion,
        }),
      );

      final data = jsonDecode(response.body);

      if (data['status'] == 'success') {
        // Save login state & driver details
        await prefs.setBool('isLoggedIn', true);
        await prefs.setString('driverId', phone);
        await prefs.setString('driverPhone', phone);
        await prefs.setString('driverName', name);
        final profile = data['profile'] is Map
            ? Map<String, dynamic>.from(data['profile'])
            : <String, dynamic>{};
        await prefs.setBool('isFreeByAdmin', profile['isFreeByAdmin'] == true);
        await prefs.setString(
          'subscriptionPlan',
          (profile['subscriptionPlan'] ?? 'none').toString(),
        );
        int expiryMs = (profile['expiryTimestamp'] as num?)?.toInt() ?? 0;
        if (expiryMs == 0 && profile['expiryDate'] != null) {
          expiryMs =
              DateTime.tryParse(profile['expiryDate'].toString())
                  ?.millisecondsSinceEpoch ??
              0;
        }
        await prefs.setInt('expiryTimestampMs', expiryMs);
        final int serverTime = (profile['serverTime'] as num?)?.toInt() ?? 0;
        await prefs.setInt(
          'serverTimeOffsetMs',
          serverTime > 0 ? serverTime - DateTime.now().millisecondsSinceEpoch : 0,
        );

        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const HomePage()),
          );
        }
      } else if (data['isUpdateRequired'] == true ||
          (data['message'] != null && data['message'].toString().toLowerCase().contains('outdated'))) {
        // 🚀 புதிய Update உள்ளது — In-App APK Download & Install Dialog காட்டு
        final latestVer = (data['latestVersion'] ?? '').toString();
        final apkUrl = (data['apkUrl'] ?? '').toString();
        if (mounted) {
          AppUpdateDialog.show(context, latestVersion: latestVer, apkUrl: apkUrl);
        }
      } else if (data['status'] == 'blocked') {
        _showBlockedDialog(data['message'] ?? 'Your access has been blocked. Please contact Admin.');
      } else if (data['status'] == 'device_conflict') {
        // 🔒 இந்த device வேற phone-கிட்ட bind — registered phone காண்பி
        final regPhone = data['registeredPhone']?.toString() ?? '';
        final regName = data['registeredName']?.toString() ?? 'Driver';
        if (mounted) _showRegisteredPhoneDialog(registeredPhone: regPhone, registeredName: regName);
      } else if (data['status'] == 'phone_conflict') {
        // 🔒 இந்த phone வேற device-ல் bind
        if (mounted) {
          _showBlockedDialog(
            data['error'] ?? 'ಈ ಮೊಬೈಲ್ ಸಂಖ್ಯೆ ಬೇರೆ ಸಾಧನದಲ್ಲಿ ನೋಂದಾಯಿತವಾಗಿದೆ. ದಯವಿಟ್ಟು Admin ಅನ್ನು ಸಂಪರ್ಕಿಸಿ.',
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? data['error'] ?? 'Login failed'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Network error: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 🔒 Dialog: இந்த device-ல் ஏற்கனவே பதிவான phone number காண்பி
  void _showRegisteredPhoneDialog({
    required String registeredPhone,
    required String registeredName,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.phone_android, color: Color(0xFF00E5FF), size: 28),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'ಈ ಫೋನಿನ ನೋಂದಣಿ ವಿವರ',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ಈ ಫೋನಿನಲ್ಲಿ ಈಗಾಗಲೇ ನೋಂದಾಯಿಸಲಾದ ವಿವರ:',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1B33),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '👤 ಹೆಸರು: $registeredName',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '📱 ಮೊಬೈಲ್: $registeredPhone',
                      style: const TextStyle(
                        color: Color(0xFF00C853),
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'ಈ ಮೊಬೈಲ್ ಸಂಖ್ಯೆಯನ್ನು ಬಳಸಿ Login ಮಾಡಿ.',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('ಮುಚ್ಚಿ', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00C853),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.pop(context);
                // Phone field-ல் registered phone auto-fill செய்
                _phoneController.text = registeredPhone;
              },
              child: const Text(
                'ಈ ID ಬಳಸಿ',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showBlockedDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 28),
              SizedBox(width: 10),
              Text('Service Blocked', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(
            message,
            style: const TextStyle(color: Colors.white70, fontSize: 16, height: 1.5),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFCC00),
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('OK', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  // 🚀 Login Page-ல் ஆப் பதிப்பைச் சோதித்தல்
  Future<void> _checkForAppUpdate() async {
    try {
      String currentAppVersion = '1.0.3';
      try {
        final info = await PackageInfo.fromPlatform();
        if (info.version.isNotEmpty) currentAppVersion = info.version;
      } catch (_) {}

      final response = await http
          .get(Uri.parse('http://43.205.135.3:3000/api/sikkithu/version'))
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200 && mounted) {
        final data = jsonDecode(response.body);
        final latestVersion = (data['latestVersion'] ?? '1.0.0').toString();
        final apkUrl = (data['apkUrl'] ?? '').toString();

        if (_isVersionOlder(currentAppVersion, latestVersion)) {
          AppUpdateDialog.show(context, latestVersion: latestVersion, apkUrl: apkUrl);
        }
      }
    } catch (e) {
      debugPrint('Login check update error: $e');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070D18),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00E5FF).withOpacity(0.35),
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(26),
                      child: Image.asset(
                        'assets/images/assist_pro_logo.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Sikkithu',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Enter your Name & Mobile number to continue',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 36),

                // 1. Name Input Field
                TextField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  decoration: InputDecoration(
                    labelText: 'Enter your Name',
                    labelStyle: const TextStyle(color: Colors.white54),
                    filled: true,
                    fillColor: const Color(0xFF131E2F),
                    prefixIcon: const Icon(Icons.person_outline, color: Color(0xFF00E5FF)),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF1E2F47)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF1E2F47)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF00E5FF), width: 1.5),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Mobile Number Input Field (10 Digits)
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    labelText: 'Enter your 10-digit Mobile Number',
                    labelStyle: const TextStyle(color: Colors.white54, letterSpacing: 0),
                    filled: true,
                    fillColor: const Color(0xFF131E2F),
                    prefixIcon: const Icon(Icons.phone_android_outlined, color: Color(0xFF00C853)),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF1E2F47)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF1E2F47)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF00C853), width: 1.5),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  ),
                ),
                const SizedBox(height: 24),

                // Login Button
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00C853),
                      foregroundColor: Colors.black,
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _isLoading ? null : _login,
                    child: _isLoading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2.5),
                          )
                        : const Text(
                            'LOGIN',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
