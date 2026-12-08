import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfilePage extends StatefulWidget {
  final String? initialDriverId;
  final bool? initialIsDailyLimitActive;
  final int? initialDailyLimitEndTime;
  final bool? initialIsAdRequired;
  final double? initialAdHoursRemaining;

  const ProfilePage({
    super.key,
    this.initialDriverId,
    this.initialIsDailyLimitActive,
    this.initialDailyLimitEndTime,
    this.initialIsAdRequired,
    this.initialAdHoursRemaining,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _name = 'Driver';
  String _phone = '-';
  bool _isFreeByAdmin = false;
  String _subscriptionPlan = 'none';
  int _expiryTimestampMs = 0;
  int _serverTimeOffsetMs = 0;
  bool _isKannada = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final savedName = prefs.getString('driverName') ?? '';
    final savedPhone = prefs.getString('driverPhone') ?? prefs.getString('driverId') ?? widget.initialDriverId ?? '';
    final isFree = prefs.getBool('isFreeByAdmin') ?? false;
    final plan = prefs.getString('subscriptionPlan') ?? 'none';
    final expiryMs = prefs.getInt('expiryTimestampMs') ?? 0;
    final offsetMs = prefs.getInt('serverTimeOffsetMs') ?? 0;
    final isKn = prefs.getBool('isTamil') ?? false;

    if (mounted) {
      setState(() {
        _name = savedName.isNotEmpty ? savedName : 'Driver';
        _phone = savedPhone.isNotEmpty ? savedPhone : '-';
        _isFreeByAdmin = isFree;
        _subscriptionPlan = plan;
        _expiryTimestampMs = expiryMs;
        _serverTimeOffsetMs = offsetMs;
        _isKannada = isKn;
        _isLoading = false;
      });
    }
  }

  Widget _buildPlanBadge() {
    final nowMs = DateTime.now().millisecondsSinceEpoch + _serverTimeOffsetMs;
    final isActive = _isFreeByAdmin || _expiryTimestampMs > nowMs;
    final bool isTrial = !_isFreeByAdmin && _subscriptionPlan == 'trial' && _expiryTimestampMs > nowMs;

    String label;
    Color accent;
    IconData icon;

    if (_isFreeByAdmin) {
      label = _isKannada ? 'ಅಡ್ಮಿನ್ ಉಚಿತ ಪ್ರವೇಶ (FREE)' : 'Free Access (Admin)';
      accent = const Color(0xFF00E676);
      icon = Icons.verified_rounded;
    } else if (isTrial) {
      final remHours = ((_expiryTimestampMs - nowMs) / (1000 * 60 * 60)).ceil();
      final days = remHours ~/ 24;
      final hrs = remHours % 24;
      final timeText = days > 0 ? '${days}d ${hrs}h' : '${remHours}h';
      label = _isKannada
          ? '5 ದಿನಗಳ ಉಚಿತ ಟ್ರಯಲ್ ($timeText ಬಾಕಿ)'
          : '5-Day Free Trial ($timeText left)';
      accent = const Color(0xFF7C4DFF);
      icon = Icons.card_giftcard_rounded;
    } else if (isActive) {
      label = _subscriptionPlan == 'weekly'
          ? (_isKannada ? 'Weekly Plan (₹49) • ಸಕ್ರಿಯ' : 'Weekly Plan (₹49) • Active')
          : (_isKannada ? 'Daily Plan (₹9) • ಸಕ್ರಿಯ' : 'Daily Plan (₹9) • Active');
      accent = const Color(0xFF00E5FF);
      icon = Icons.workspace_premium_rounded;
    } else {
      label = _isKannada ? 'Subscription ಅವಧಿ ಮುಗಿದಿದೆ' : 'Trial / Plan Expired';
      accent = const Color(0xFFFF6D00);
      icon = Icons.info_outline_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withOpacity(0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: accent),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: accent,
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070D18),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D1726),
        elevation: 0,
        title: const Text(
          'Profile',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF00C853)))
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 20),
                    // User Profile Card
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131E2F),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF1E2F47)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // Avatar Icon
                          Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFF00E5FF), Color(0xFF00C853)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF00E5FF).withOpacity(0.3),
                                  blurRadius: 16,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.person,
                                size: 48,
                                color: Colors.black,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Driver Name
                          Text(
                            _name,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Mobile Number Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0A121E),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(color: const Color(0xFF1E2F47)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.phone_android,
                                  size: 18,
                                  color: Color(0xFF00C853),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _phone,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          _buildPlanBadge(),
                        ],
                      ),
                    ),

                    const Spacer(),
                  ],
                ),
              ),
            ),
    );
  }
}
