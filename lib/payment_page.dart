import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PaymentPage extends StatefulWidget {
  final String driverId;
  final bool isTamil;
  final bool isDarkMode;
  final bool hasActivePaidPlan;
  final String currentPlan;
  final int expiryTimestampMs;

  const PaymentPage({
    super.key,
    required this.driverId,
    required this.isTamil,
    required this.isDarkMode,
    this.hasActivePaidPlan = false,
    this.currentPlan = 'none',
    this.expiryTimestampMs = 0,
  });

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> with WidgetsBindingObserver {
  static const String _baseUrl = 'http://43.205.135.3:3000';
  static const MethodChannel _coreChannel = MethodChannel('com.summa.app/core');
  static const String _prefPendingOrderId = 'pending_rzp_order_id';
  static const String _prefPendingPlanId = 'pending_rzp_plan_id';

  late Razorpay _razorpay;
  bool _isCreatingOrder = false;
  bool _isCreatingQr = false;
  bool _awaitingUpiReturn = false;
  bool _isVerifying = false;
  bool _showRecoveryPrompt = false;
  bool _handledSuccess = false;
  bool _disabledAccessibilityForPayment = false;

  String? _activeOrderId;
  String? _activeOrderPlanId;
  String _selectedPlanId = 'weekly';
  Timer? _resumeRecoveryTimer;

  bool get _isBusy => _isCreatingOrder || _isCreatingQr || _isVerifying;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    _checkStoredPendingOrderOnStart();
  }

  @override
  void dispose() {
    _resumeRecoveryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _razorpay.clear();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When returning from GPay / PhonePe / Paytm (or Razorpay CheckoutActivity),
    // give razorpay_flutter 2 seconds to emit EVENT_PAYMENT_SUCCESS / ERROR.
    // If the callback is lost or stuck, automatically query backend order status.
    if (state == AppLifecycleState.resumed &&
        _awaitingUpiReturn &&
        !_isVerifying &&
        !_handledSuccess &&
        _activeOrderId != null) {
      _resumeRecoveryTimer?.cancel();
      _resumeRecoveryTimer = Timer(const Duration(seconds: 2), () {
        if (!mounted || _handledSuccess || _isVerifying || !_awaitingUpiReturn) return;
        _checkPendingOrderStatus(isAuto: true);
      });
    }
  }

  Future<void> _checkStoredPendingOrderOnStart() async {
    final prefs = await SharedPreferences.getInstance();
    final storedOrderId = prefs.getString(_prefPendingOrderId);
    final storedPlanId = prefs.getString(_prefPendingPlanId);
    if (storedOrderId != null && storedOrderId.isNotEmpty) {
      _activeOrderId = storedOrderId;
      _activeOrderPlanId = storedPlanId;
      await _checkPendingOrderStatus(isAuto: true);
    }
  }

  Future<void> _savePendingOrder(String orderId, String planId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefPendingOrderId, orderId);
    await prefs.setString(_prefPendingPlanId, planId);
  }

  Future<void> _clearPendingOrder() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefPendingOrderId);
    await prefs.remove(_prefPendingPlanId);
  }

  Future<bool> _ensureBankingModeBeforePayment() async {
    try {
      final bool isServiceOn = await _coreChannel.invokeMethod<bool>('isServiceEnabled') ?? false;
      if (!isServiceOn) {
        return true;
      }

      // Auto-enable Banking Mode: turn OFF Accessibility Service & HUD before opening payment apps
      await _coreChannel.invokeMethod('disableAccessibility');
      await Future.delayed(const Duration(milliseconds: 450));

      final bool stillOn = await _coreChannel.invokeMethod<bool>('isServiceEnabled') ?? false;
      if (!stillOn) {
        _disabledAccessibilityForPayment = true;
        return true;
      }

      if (!mounted) return false;
      final shouldContinue = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: widget.isDarkMode ? const Color(0xFF0C172C) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              const Icon(Icons.account_balance, color: Color(0xFF00E676), size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.isTamil ? 'Banking Mode தேவை' : 'Turn Off Accessibility',
                  style: TextStyle(
                    color: widget.isDarkMode ? Colors.white : const Color(0xFF111827),
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            widget.isTamil
                ? 'UPI / வங்கி ஆப்புகள் பாதுகாப்பு எச்சரிக்கை காட்டாமல் இருக்க, முதலில் Accessibility Setting-ஐ OFF செய்யவும்.'
                : 'Please turn OFF Accessibility Service so UPI / banking apps open without security warnings.',
            style: TextStyle(
              color: widget.isDarkMode ? Colors.white70 : const Color(0xFF475569),
              fontSize: 13.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                widget.isTamil ? 'தொடர்க' : 'Continue Anyway',
                style: const TextStyle(color: Colors.white54),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00E676),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.pop(ctx, false);
                _coreChannel.invokeMethod('openAccessibilitySettings');
              },
              child: Text(
                widget.isTamil ? 'Settings திற' : 'Open Settings',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
      return shouldContinue == true;
    } catch (e) {
      debugPrint('[BankingMode] Auto-disable check error: $e');
      return true;
    }
  }

  Future<void> _startCheckout(String planId) async {
    if (_isBusy) return;

    final canProceed = await _ensureBankingModeBeforePayment();
    if (!canProceed || !mounted) return;

    setState(() {
      _isCreatingOrder = true;
      _showRecoveryPrompt = false;
      _handledSuccess = false;
      _selectedPlanId = planId;
      _activeOrderPlanId = planId;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final phone = prefs.getString('driverPhone') ?? widget.driverId;
      final name = prefs.getString('driverName') ?? 'Driver';

      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/clicker-subscription/create-order'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'driver_id': widget.driverId,
              'plan_id': planId,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);
      if (response.statusCode != 200 || data['status'] != 'success') {
        throw Exception(data['message'] ?? 'Failed to create payment order');
      }

      final String keyId = (data['key_id'] ?? '').toString();
      final String orderId = (data['order_id'] ?? '').toString();
      final int amountPaise = (data['amount'] as num?)?.toInt() ?? (planId == 'weekly' ? 4900 : 900);

      if (keyId.isEmpty || orderId.isEmpty) {
        throw Exception('Invalid Razorpay order response from server');
      }

      _activeOrderId = orderId;
      await _savePendingOrder(orderId, planId);

      final options = {
        'key': keyId,
        'amount': amountPaise,
        'name': 'SUMMA',
        'order_id': orderId,
        'description': planId == 'weekly'
            ? 'Weekly Plan - 7 Days Unlimited Access'
            : 'Daily Plan - 24 Hours Unlimited Access',
        'prefill': {
          'contact': phone,
          'name': name,
        },
        'theme': {
          'color': '#00E5FF',
        },
      };

      if (mounted) {
        setState(() {
          _isCreatingOrder = false;
          _awaitingUpiReturn = true;
        });
      }

      _razorpay.open(options);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCreatingOrder = false;
          _awaitingUpiReturn = false;
        });
        _showErrorSnack(e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse response) async {
    _resumeRecoveryTimer?.cancel();
    if (!mounted || _handledSuccess) return;

    setState(() {
      _awaitingUpiReturn = false;
      _showRecoveryPrompt = false;
      _isVerifying = true;
    });

    try {
      final verifyRes = await http
          .post(
            Uri.parse('$_baseUrl/api/clicker-subscription/verify-payment'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'driver_id': widget.driverId,
              'plan_id': _activeOrderPlanId ?? _selectedPlanId,
              'razorpay_order_id': response.orderId ?? _activeOrderId ?? '',
              'razorpay_payment_id': response.paymentId ?? '',
              'razorpay_signature': response.signature ?? '',
            }),
          )
          .timeout(const Duration(seconds: 20));

      final data = jsonDecode(verifyRes.body);
      if (verifyRes.statusCode == 200 && data['status'] == 'success') {
        await _showSuccessAndExit(Map<String, dynamic>.from(data['subscription'] ?? {}));
      } else {
        throw Exception(data['message'] ?? 'Payment verification failed');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isVerifying = false;
          _showRecoveryPrompt = _activeOrderId != null;
        });
        _showErrorSnack(e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> _checkPendingOrderStatus({required bool isAuto}) async {
    final orderId = _activeOrderId;
    if (orderId == null || orderId.isEmpty || _isVerifying || _handledSuccess) return;

    setState(() {
      _isVerifying = true;
    });

    try {
      final res = await http
          .post(
            Uri.parse('$_baseUrl/api/clicker-subscription/check-order-status'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'driver_id': widget.driverId,
              'order_id': orderId,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['paid'] == true) {
        await _showSuccessAndExit(Map<String, dynamic>.from(data['subscription'] ?? {}));
        return;
      }

      if (!mounted) return;
      setState(() {
        _isVerifying = false;
        _awaitingUpiReturn = false;
        _showRecoveryPrompt = true;
      });

      if (!isAuto) {
        _showErrorSnack(
          widget.isTamil
              ? 'கட்டணம் இன்னும் உறுதிப்படுத்தப்படவில்லை. சற்று நேரத்தில் மீண்டும் Verify அழுத்தவும்.'
              : 'Payment not confirmed yet. If money was deducted, tap Verify Status again.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isVerifying = false;
        _awaitingUpiReturn = false;
        _showRecoveryPrompt = true;
      });
      if (!isAuto) {
        _showErrorSnack(
          widget.isTamil
              ? 'சரிபார்ப்பதில் தாமதம். மீண்டும் Verify அழுத்தவும்.'
              : 'Network error while verifying payment. Please tap Verify Status.',
        );
      }
    }
  }

  Future<void> _showSuccessAndExit(Map<String, dynamic> subscription) async {
    _handledSuccess = true;
    _awaitingUpiReturn = false;
    _showRecoveryPrompt = false;
    await _clearPendingOrder();

    if (!mounted) return;
    setState(() => _isVerifying = false);

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.isDarkMode ? const Color(0xFF0C172C) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF00C853), size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.isTamil ? 'கட்டணம் வெற்றி!' : 'Payment Successful!',
                style: TextStyle(
                  color: widget.isDarkMode ? Colors.white : const Color(0xFF111827),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          _disabledAccessibilityForPayment
              ? (widget.isTamil
                  ? 'உங்கள் Subscription வெற்றிகரமாக செயல்படுத்தப்பட்டது!\n\n🏦 பாதுகாப்பான Payment-க்காக Banking Mode ஆன் செய்யப்பட்டு Accessibility நிறுத்தப்பட்டுள்ளது. Auto-Clicker தொடங்க Home Page-ல் மீண்டும் Accessibility-ஐ ON செய்யவும்.'
                  : 'Your subscription is now active!\n\n🏦 Accessibility was turned off for safe UPI payment. Please re-enable SUMMA Accessibility on the Home Page to start auto-clicking.')
              : (widget.isTamil
                  ? 'உங்கள் Subscription வெற்றிகரமாக செயல்படுத்தப்பட்டது! இப்போது SUMMA Auto-Clicker-ஐப் பயன்படுத்தலாம்.'
                  : 'Your subscription is now active! SUMMA Auto-Clicker is unlocked.'),
          style: TextStyle(
            color: widget.isDarkMode ? Colors.white70 : const Color(0xFF475569),
            fontSize: 14,
            height: 1.4,
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00C853),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              widget.isTamil ? 'தொடங்கு' : 'Start Using',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (mounted) {
      Navigator.pop(context, subscription);
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    _resumeRecoveryTimer?.cancel();
    if (!mounted || _handledSuccess) return;
    setState(() {
      _isCreatingOrder = false;
      _awaitingUpiReturn = false;
      _isVerifying = false;
      _showRecoveryPrompt = _activeOrderId != null;
    });
    final msg = response.message?.isNotEmpty == true
        ? response.message!
        : (widget.isTamil ? 'கட்டணம் ரத்து செய்யப்பட்டது அல்லது தோல்வியடைந்தது.' : 'Payment cancelled or failed.');
    _showErrorSnack(msg);
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    if (!mounted) return;
    setState(() {
      _isCreatingOrder = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('External wallet selected: ${response.walletName ?? ''}'),
        backgroundColor: Colors.blueAccent,
      ),
    );
  }

  void _dismissRecoveryPrompt() {
    _clearPendingOrder();
    setState(() {
      _showRecoveryPrompt = false;
      _awaitingUpiReturn = false;
      _activeOrderId = null;
    });
  }

  void _showErrorSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.isDarkMode ? const Color(0xFF070D18) : const Color(0xFFF0F4F8);
    final appBarBg = widget.isDarkMode ? const Color(0xFF070D18) : Colors.white;
    final textPrimary = widget.isDarkMode ? Colors.white : const Color(0xFF111827);
    final textSecondary = widget.isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final cardBg = widget.isDarkMode ? const Color(0xFF0B1426) : Colors.white;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: appBarBg,
        elevation: 0,
        iconTheme: IconThemeData(color: textPrimary),
        title: Text(
          widget.isTamil ? 'Subscription Plans' : 'Choose Your Plan',
          style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
        ),
      ),
      body: Stack(
        children: [
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_showRecoveryPrompt && _activeOrderId != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFFF9800), width: 1.4),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.sync_problem_rounded, color: Color(0xFFFF9800), size: 22),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  widget.isTamil
                                      ? 'பணம் அனுப்பிவிட்டீர்களா?'
                                      : 'Completed payment in UPI app?',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, color: Colors.white54, size: 18),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: _dismissRecoveryPrompt,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.isTamil
                                ? 'UPI ஆப்பிலிருந்து திரும்பியதும் தானாக update ஆகவில்லை என்றால் கீழே உள்ள "Verify Status" பட்டனை அழுத்தவும்.'
                                : 'If your payment succeeded in GPay/PhonePe and did not reflect immediately, tap Verify Status below.',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _isBusy ? null : () => _checkPendingOrderStatus(isAuto: false),
                                  icon: const Icon(Icons.verified_rounded, size: 16),
                                  label: Text(
                                    widget.isTamil ? 'Verify Status' : 'Verify Status',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF00C853),
                                    foregroundColor: Colors.black,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              TextButton(
                                onPressed: _dismissRecoveryPrompt,
                                child: Text(
                                  widget.isTamil ? 'ரத்து செய்' : 'Dismiss',
                                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0D213F), Color(0xFF0A1426)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.45)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF00E5FF).withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.bolt_rounded, color: Color(0xFF00E5FF), size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                widget.isTamil
                                    ? 'SUMMA Auto-Clicker Pro'
                                    : 'Unlock SUMMA Auto-Clicker',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.hasActivePaidPlan
                              ? (widget.isTamil
                                  ? 'உங்கள் தற்போதைய Plan இன்னும் செயலில் உள்ளது. இப்போது Pay செய்தால் மீதமுள்ள நேரத்துடன் புதிய நேரம் சேர்க்கப்படும்.'
                                  : 'Your current plan is still active. Renewing now adds the new duration on top of your remaining time.')
                              : (widget.isTamil
                                  ? 'Rapido & OLA சவாரிகளை வேகமாக auto-accept செய்ய கீழே உள்ள Plan-களில் ஒன்றைத் தேர்ந்தெடுக்கவும்.'
                                  : 'Select a plan below for instant, uninterrupted ride auto-accept across supported apps.'),
                          style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // ── Plan 1: Daily Plan (₹9 / 24 Hours) ──
                  _buildPlanCard(
                    planId: 'daily',
                    title: widget.isTamil ? 'தினசரி திட்டம் (Daily Plan)' : 'Daily Plan',
                    price: '₹9',
                    durationLabel: widget.isTamil ? 'சரியாக 24 மணி நேரம்' : 'Valid for 24 Hours',
                    subtitle: widget.isTamil
                        ? 'கட்டணம் செலுத்திய நொடியிலிருந்து 24 மணி நேர Countdown'
                        : 'Exact 24-hour countdown from payment',
                    features: [
                      widget.isTamil ? '24 மணி நேர முழு Auto-Clicker அனுமதி' : 'Full 24-hour Auto-Clicker access',
                      widget.isTamil ? '1ms, 10ms, 50ms அதிவேக கிளிக்' : 'Ultra-fast 1ms, 10ms, 50ms click speed',
                      widget.isTamil ? 'Smart Fare & Location Profiles' : 'Smart Fare & Location Profiles',
                    ],
                    accentColor: const Color(0xFF00E5FF),
                    cardBg: cardBg,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    isRecommended: false,
                  ),

                  const SizedBox(height: 18),

                  // ── Plan 2: Weekly Plan (₹49 / 7 Days - 168 Hours) ──
                  _buildPlanCard(
                    planId: 'weekly',
                    title: widget.isTamil ? 'வாராந்திர திட்டம் (Weekly Plan)' : 'Weekly Plan',
                    price: '₹49',
                    durationLabel: widget.isTamil ? '7 நாட்கள் (168 மணி நேரம்)' : 'Valid for 7 Days (168 Hours)',
                    subtitle: widget.isTamil
                        ? '₹14 சேமிப்பு • 7 நாட்களுக்கு தடையில்லா சேவை'
                        : 'Save ₹14 • 7 days uninterrupted access',
                    features: [
                      widget.isTamil ? '7 நாட்கள் (168 மணி நேரம்) முழு அனுமதி' : 'Full 7-day (168 hours) access',
                      widget.isTamil ? 'தினமும் புதுப்பிக்க வேண்டிய அவசியமில்லை' : 'No daily renewal hassle',
                      widget.isTamil ? 'அனைத்து Pro அம்சங்களும் உடனடி Unlock' : 'Instant unlock for all Pro features',
                    ],
                    accentColor: const Color(0xFF00C853),
                    cardBg: cardBg,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    isRecommended: true,
                  ),

                  const SizedBox(height: 22),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_outline, size: 15, color: textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        widget.isTamil
                            ? 'Razorpay மூலம் 100% பாதுகாப்பான UPI / Card கட்டணம்'
                            : '100% Secure Payment powered by Razorpay',
                        style: TextStyle(color: textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          if (_isBusy)
            Container(
              color: Colors.black.withOpacity(0.65),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Color(0xFF00E5FF)),
                    const SizedBox(height: 14),
                    Text(
                      _isCreatingOrder
                          ? (widget.isTamil ? 'Order தயாராகிறது...' : 'Preparing payment...')
                          : _isCreatingQr
                              ? (widget.isTamil ? 'QR Code தயாராகிறது...' : 'Generating QR code...')
                              : (widget.isTamil ? 'கட்டணம் சரிபார்க்கப்படுகிறது...' : 'Verifying payment...'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPlanCard({
    required String planId,
    required String title,
    required String price,
    required String durationLabel,
    required String subtitle,
    required List<String> features,
    required Color accentColor,
    required Color cardBg,
    required Color textPrimary,
    required Color textSecondary,
    required bool isRecommended,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isRecommended ? accentColor : accentColor.withOpacity(0.45),
          width: isRecommended ? 2.0 : 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(isRecommended ? 0.16 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isRecommended)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: accentColor.withOpacity(0.6)),
                        ),
                        child: Text(
                          widget.isTamil ? 'சிறந்த தேர்வு • BEST VALUE' : 'BEST VALUE',
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    Text(
                      title,
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      durationLabel,
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    price,
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    planId == 'weekly' ? '7 Days' : '24 Hrs',
                    style: TextStyle(color: textSecondary, fontSize: 11.5),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(color: textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          ...features.map(
            (f) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: accentColor, size: 17),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      f,
                      style: TextStyle(color: textPrimary, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: Colors.black,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _isBusy ? null : () => _startCheckout(planId),
              child: Text(
                widget.isTamil ? '$price செலுத்தி தொடங்கு' : 'Pay $price & Activate',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: accentColor,
                side: BorderSide(color: accentColor.withOpacity(0.75), width: 1.3),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _isBusy ? null : () => _startQrPayment(planId),
              icon: Icon(Icons.qr_code_2_rounded, color: accentColor, size: 20),
              label: Text(
                widget.isTamil
                    ? 'QR Code மூலம் செலுத்தவும் (மற்றொரு போன்)'
                    : 'Pay via QR Code (Another Phone)',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _startQrPayment(String planId) async {
    if (_isBusy) return;

    setState(() {
      _isCreatingQr = true;
      _handledSuccess = false;
      _disabledAccessibilityForPayment = false;
    });

    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/clicker-subscription/create-qr'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'driver_id': widget.driverId,
              'plan_id': planId,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);
      if (response.statusCode != 200 || data['status'] != 'success') {
        throw Exception(data['message'] ?? 'Failed to create QR code');
      }

      final String qrId = (data['qr_id'] ?? '').toString();
      final String imageUrl = (data['image_url'] ?? '').toString();
      final String qrString = (data['qr_string'] ?? '').toString();
      final int amountRupees = (data['amount'] as num?)?.toInt() ?? (planId == 'weekly' ? 49 : 9);
      final int closeBySec = (data['close_by'] as num?)?.toInt() ?? 0;

      if (qrId.isEmpty || (imageUrl.isEmpty && qrString.isEmpty)) {
        throw Exception('Invalid QR response from server');
      }

      if (!mounted) return;
      setState(() => _isCreatingQr = false);

      final dialogResult = await showDialog<dynamic>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => _QrPaymentDialog(
          baseUrl: _baseUrl,
          driverId: widget.driverId,
          planId: planId,
          qrId: qrId,
          imageUrl: imageUrl,
          qrString: qrString,
          amountRupees: amountRupees,
          closeByEpochSec: closeBySec,
          isTamil: widget.isTamil,
          isDarkMode: widget.isDarkMode,
        ),
      );

      if (!mounted) return;
      if (dialogResult is Map && dialogResult['paid'] == true) {
        final sub = Map<String, dynamic>.from(dialogResult['subscription'] ?? {});
        await _showSuccessAndExit(sub);
      } else if (dialogResult == 'regenerate') {
        await _startQrPayment(planId);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCreatingQr = false);
        _showErrorSnack(e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }
}

class _QrPaymentDialog extends StatefulWidget {
  final String baseUrl;
  final String driverId;
  final String planId;
  final String qrId;
  final String imageUrl;
  final String qrString;
  final int amountRupees;
  final int closeByEpochSec;
  final bool isTamil;
  final bool isDarkMode;

  const _QrPaymentDialog({
    required this.baseUrl,
    required this.driverId,
    required this.planId,
    required this.qrId,
    required this.imageUrl,
    required this.qrString,
    required this.amountRupees,
    required this.closeByEpochSec,
    required this.isTamil,
    required this.isDarkMode,
  });

  @override
  State<_QrPaymentDialog> createState() => _QrPaymentDialogState();
}

class _QrPaymentDialogState extends State<_QrPaymentDialog> {
  Timer? _pollTimer;
  Timer? _countdownTimer;
  bool _isChecking = false;
  bool _isManualChecking = false;
  bool _isExpired = false;
  bool _paidHandled = false;
  int _remainingSec = 900;
  String? _statusHint;
  QrPainter? _qrPainter;

  @override
  void initState() {
    super.initState();
    if (widget.qrString.isNotEmpty) {
      final validation = QrValidator.validate(
        data: widget.qrString,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
      );
      if (validation.isValid && validation.qrCode != null) {
        _qrPainter = QrPainter.withQr(
          qr: validation.qrCode!,
          gapless: true,
        );
      }
    }
    if (widget.closeByEpochSec > 0) {
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      _remainingSec = (widget.closeByEpochSec - nowSec).clamp(0, 900);
    }

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _paidHandled) {
        timer.cancel();
        return;
      }
      if (_remainingSec <= 1) {
        timer.cancel();
        _pollTimer?.cancel();
        setState(() {
          _remainingSec = 0;
          _isExpired = true;
        });
      } else {
        setState(() => _remainingSec--);
      }
    });

    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _checkQrStatus(isManual: false);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkQrStatus({required bool isManual}) async {
    if (_paidHandled || _isExpired || !mounted) return;
    if (!isManual && _isChecking) return;
    if (isManual && _isManualChecking) return;

    setState(() {
      _isChecking = true;
      if (isManual) {
        _isManualChecking = true;
        _statusHint = null;
      }
    });

    try {
      final res = await http
          .post(
            Uri.parse('${widget.baseUrl}/api/clicker-subscription/check-qr-status'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'driver_id': widget.driverId,
              'qr_id': widget.qrId,
              'plan_id': widget.planId,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (!mounted || _paidHandled) return;

      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['paid'] == true) {
        _paidHandled = true;
        _pollTimer?.cancel();
        _countdownTimer?.cancel();
        final subscription = Map<String, dynamic>.from(
          data['subscription'] ??
              {
                'isFreeByAdmin': false,
                'subscriptionPlan': data['subscriptionPlan'] ?? widget.planId,
                'expiryTimestamp': data['expiryTimestamp'] ?? 0,
                'serverTime': data['serverTime'] ?? DateTime.now().millisecondsSinceEpoch,
              },
        );
        Navigator.of(context).pop({'paid': true, 'subscription': subscription});
        return;
      }

      final qrStatus = (data['status'] ?? '').toString().toLowerCase();
      if (qrStatus == 'closed') {
        _pollTimer?.cancel();
        _countdownTimer?.cancel();
        setState(() {
          _isChecking = false;
          _isManualChecking = false;
          _isExpired = true;
          _remainingSec = 0;
        });
        return;
      }

      setState(() {
        _isChecking = false;
        _isManualChecking = false;
        if (isManual) {
          _statusHint = widget.isTamil
              ? 'கட்டணம் இன்னும் வரவில்லை. Scan செய்து செலுத்தியதும் தானாகவே அப்டேட் ஆகும்.'
              : 'Payment not received yet. It will unlock automatically once paid.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _isManualChecking = false;
        if (isManual) {
          _statusHint = widget.isTamil
              ? 'நெட்வொர்க் தாமதம். மீண்டும் முயற்சிக்கவும்.'
              : 'Network delay while checking. Please try again.';
        }
      });
    }
  }

  String _formatMinSec(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _buildQrVisual() {
    if (_qrPainter != null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF00E5FF), width: 2.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00E5FF).withOpacity(0.18),
              blurRadius: 16,
              spreadRadius: 1,
            ),
          ],
        ),
        child: SizedBox(
          width: 248,
          height: 248,
          child: CustomPaint(
            size: const Size(248, 248),
            painter: _qrPainter,
          ),
        ),
      );
    }

    // Fallback: zoom & crop onto the center QR area of Razorpay's poster image
    return Container(
      width: 268,
      height: 268,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF00E5FF), width: 2.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Transform.scale(
          scale: 2.15,
          alignment: const Alignment(0.0, -0.05),
          child: Image.network(
            widget.imageUrl,
            width: 268,
            height: 268,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return const Center(
                child: CircularProgressIndicator(color: Color(0xFF00E5FF)),
              );
            },
            errorBuilder: (context, error, stackTrace) {
              return const Center(
                child: Icon(Icons.broken_image_rounded, color: Colors.redAccent, size: 48),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.isDarkMode ? const Color(0xFF0C172C) : Colors.white;
    final textPrimary = widget.isDarkMode ? Colors.white : const Color(0xFF111827);
    final textSecondary = widget.isDarkMode ? Colors.white70 : const Color(0xFF475569);

    return Dialog(
      backgroundColor: bg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.qr_code_scanner_rounded, color: Color(0xFF00E5FF), size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.isTamil
                          ? 'QR Scan செய்து ₹${widget.amountRupees} செலுத்தவும்'
                          : 'Scan & Pay ₹${widget.amountRupees}',
                      style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: textSecondary, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => Navigator.of(context).pop(null),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                widget.isTamil
                    ? 'மற்றொரு போனில் உள்ள GPay / PhonePe / Paytm மூலம் கீழே உள்ள QR Code-ஐ Scan செய்யவும்.'
                    : 'Scan with GPay / PhonePe / Paytm from another phone.',
                textAlign: TextAlign.center,
                style: TextStyle(color: textSecondary, fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 14),
              if (_isExpired)
                Container(
                  width: 260,
                  height: 260,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.redAccent),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.timer_off_rounded, color: Colors.redAccent, size: 44),
                      const SizedBox(height: 10),
                      Text(
                        widget.isTamil ? 'QR Code காலாவதியானது' : 'QR Code Expired',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.isTamil
                            ? 'புதிய QR Code உருவாக்கி செலுத்தவும்.'
                            : 'Tap below to generate a fresh QR code.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                )
              else
                _buildQrVisual(),
              const SizedBox(height: 14),
              if (!_isExpired)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00E5FF).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _isChecking ? const Color(0xFF00C853) : const Color(0xFF00E5FF),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        widget.isTamil
                            ? 'கட்டணத்திற்காக காத்திருக்கிறது... (${_formatMinSec(_remainingSec)})'
                            : 'Waiting for payment... (${_formatMinSec(_remainingSec)})',
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_statusHint != null) ...[
                const SizedBox(height: 10),
                Text(
                  _statusHint!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFFFF9800), fontSize: 11.5),
                ),
              ],
              const SizedBox(height: 16),
              if (_isExpired)
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.of(context).pop('regenerate'),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(
                      widget.isTamil ? 'புதிய QR உருவாக்கு' : 'Generate New QR',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00E5FF),
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                )
              else
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(null),
                      child: Text(
                        widget.isTamil ? 'ரத்து செய்' : 'Cancel',
                        style: TextStyle(color: textSecondary, fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton.icon(
                          onPressed: _isManualChecking ? null : () => _checkQrStatus(isManual: true),
                          icon: _isManualChecking
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                                )
                              : const Icon(Icons.verified_rounded, size: 17),
                          label: Text(
                            widget.isTamil ? 'சரிபார்' : 'I Have Paid / Check',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF00C853),
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
