import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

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
  static const String _telegramDirectUrl = 'https://t.me/sikkithu?direct';
  static const String _instagramUrl = 'https://www.instagram.com/sikkithu?knvt=amY3ZWN5cjFlcnl3';
  static const String _facebookUrl = 'https://www.facebook.com/share/1EjXvxATuy/';

  String _name = 'Driver';
  String _phone = '-';
  bool _isFreeByAdmin = false;
  String _subscriptionPlan = 'none';
  int _expiryTimestampMs = 0;
  int _serverTimeOffsetMs = 0;
  bool _isKannada = false;
  bool _isDarkMode = true;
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
    final isDark = prefs.getBool('isDarkMode') ?? true;

    if (mounted) {
      setState(() {
        _name = savedName.isNotEmpty ? savedName : 'Driver';
        _phone = savedPhone.isNotEmpty ? savedPhone : '-';
        _isFreeByAdmin = isFree;
        _subscriptionPlan = plan;
        _expiryTimestampMs = expiryMs;
        _serverTimeOffsetMs = offsetMs;
        _isKannada = isKn;
        _isDarkMode = isDark;
        _isLoading = false;
      });
    }
  }

  Future<void> _launchExternalLink(String url, String appLabel) async {
    bool launched = false;
    try {
      final uri = Uri.parse(url);
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isKannada
                ? '$appLabel ತೆರೆಯಲು ಸಾಧ್ಯವಾಗಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.'
                : 'Could not open $appLabel. Please check if the app or browser is available.',
          ),
          backgroundColor: const Color(0xFFEF4444),
          duration: const Duration(seconds: 3),
        ),
      );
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
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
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

  Widget _buildTelegramSupportCard({
    required Color cardBg,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    const telegramBlue = Color(0xFF26A5E4);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _launchExternalLink(_telegramDirectUrl, 'Telegram'),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: _isDarkMode ? const Color(0xFF0F2033) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: telegramBlue.withValues(alpha: _isDarkMode ? 0.55 : 0.45),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: telegramBlue.withValues(alpha: _isDarkMode ? 0.16 : 0.10),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: telegramBlue.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: CustomPaint(
                  size: const Size(46, 46),
                  painter: _TelegramLogoPainter(),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isKannada ? 'Telegram ನಲ್ಲಿ ಚಾಟ್ ಮಾಡಿ' : 'Chat on Telegram',
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _isKannada
                          ? 'ಸಹಾಯ ಮತ್ತು ಬೆಂಬಲಕ್ಕಾಗಿ Admin ಅನ್ನು ನೇರವಾಗಿ ಸಂಪರ್ಕಿಸಿ'
                          : 'Contact Admin directly for help & support',
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: 12.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: telegramBlue.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 15,
                  color: telegramBlue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSocialTile({
    required String title,
    required String subtitle,
    required CustomPainter logoPainter,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSecondary,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: _isDarkMode ? 0.22 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                CustomPaint(
                  size: const Size(38, 38),
                  painter: logoPainter,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: textSecondary,
                          fontSize: 11,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaffoldBg = _isDarkMode ? const Color(0xFF070D18) : const Color(0xFFF6F7F9);
    final appBarBg = _isDarkMode ? const Color(0xFF0D1726) : Colors.white;
    final cardBg = _isDarkMode ? const Color(0xFF131E2F) : Colors.white;
    final cardBorder = _isDarkMode ? const Color(0xFF1E2F47) : const Color(0xFFE2E8F0);
    final badgeBg = _isDarkMode ? const Color(0xFF0A121E) : const Color(0xFFF1F5F9);
    final textPrimary = _isDarkMode ? Colors.white : const Color(0xFF111827);
    final textSecondary = _isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: appBarBg,
        elevation: _isDarkMode ? 0 : 0.5,
        title: Text(
          _isKannada ? 'ಪ್ರೊಫೈಲ್ (Profile)' : 'Profile',
          style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF00C853)))
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    // User Profile Card
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 24),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: cardBorder),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: _isDarkMode ? 0.30 : 0.06),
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
                                  color: const Color(0xFF00E5FF).withValues(alpha: 0.30),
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
                            style: TextStyle(
                              color: textPrimary,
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
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(color: cardBorder),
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
                                  style: TextStyle(
                                    color: textPrimary,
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

                    const SizedBox(height: 22),

                    // Help & Support Header
                    Text(
                      _isKannada ? 'ಸಹಾಯ ಮತ್ತು ಬೆಂಬಲ' : 'Help & Support',
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Primary Telegram Direct Chat Card
                    _buildTelegramSupportCard(
                      cardBg: cardBg,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),

                    const SizedBox(height: 22),

                    // Follow Us Header
                    Text(
                      _isKannada ? 'ನಮ್ಮನ್ನು ಅನುಸರಿಸಿ' : 'Follow Us',
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Instagram & Facebook Social Row
                    Row(
                      children: [
                        _buildSocialTile(
                          title: 'Instagram',
                          subtitle: _isKannada ? 'ಅಪ್‌ಡೇಟ್‌ಗಳು' : 'Updates & Tips',
                          logoPainter: _InstagramLogoPainter(),
                          cardBg: cardBg,
                          cardBorder: cardBorder,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          onTap: () => _launchExternalLink(_instagramUrl, 'Instagram'),
                        ),
                        const SizedBox(width: 12),
                        _buildSocialTile(
                          title: 'Facebook',
                          subtitle: _isKannada ? 'ಫೇಸ್‌ಬುಕ್ ಪುಟ' : 'Community Page',
                          logoPainter: _FacebookLogoPainter(),
                          cardBg: cardBg,
                          cardBorder: cardBorder,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          onTap: () => _launchExternalLink(_facebookUrl, 'Facebook'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Crisp Custom Vector Brand Logos (Zero extra package bloat)
// ─────────────────────────────────────────────────────────────────────────────

class _TelegramLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bgPaint = Paint()
      ..color = const Color(0xFF26A5E4)
      ..isAntiAlias = true;
    canvas.drawCircle(Offset(w / 2, h / 2), w / 2, bgPaint);

    // Classic white paper-plane silhouette
    final planePath = Path()
      ..moveTo(w * 0.76, h * 0.27)
      ..lineTo(w * 0.18, h * 0.49)
      ..lineTo(w * 0.37, h * 0.56)
      ..lineTo(w * 0.41, h * 0.73)
      ..lineTo(w * 0.50, h * 0.64)
      ..lineTo(w * 0.65, h * 0.74)
      ..close();

    canvas.drawPath(
      planePath,
      Paint()
        ..color = Colors.white
        ..isAntiAlias = true,
    );

    // Subtle inner fold shadow for crisp depth
    final creasePath = Path()
      ..moveTo(w * 0.37, h * 0.56)
      ..lineTo(w * 0.67, h * 0.35)
      ..lineTo(w * 0.44, h * 0.59)
      ..lineTo(w * 0.41, h * 0.73)
      ..close();

    canvas.drawPath(
      creasePath,
      Paint()
        ..color = const Color(0xFFC8DAEA)
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _InstagramLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    final bgRRect = RRect.fromRectAndRadius(rect, Radius.circular(w * 0.25));
    final bgPaint = Paint()
      ..isAntiAlias = true
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [
          Color(0xFFF58529),
          Color(0xFFDD2A7B),
          Color(0xFF8134AF),
        ],
      ).createShader(rect);
    canvas.drawRRect(bgRRect, bgPaint);

    final strokePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.075
      ..isAntiAlias = true;

    // Outer camera frame
    final frameRect = Rect.fromCenter(
      center: Offset(w / 2, h / 2),
      width: w * 0.56,
      height: h * 0.56,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(frameRect, Radius.circular(w * 0.16)),
      strokePaint,
    );

    // Center camera lens
    canvas.drawCircle(Offset(w / 2, h / 2), w * 0.135, strokePaint);

    // Top-right flash dot
    canvas.drawCircle(
      Offset(w * 0.645, h * 0.355),
      w * 0.042,
      Paint()
        ..color = Colors.white
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FacebookLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final circlePath = Path()..addOval(Offset.zero & size);
    canvas.drawPath(
      circlePath,
      Paint()
        ..color = const Color(0xFF1877F2)
        ..isAntiAlias = true,
    );

    canvas.save();
    canvas.clipPath(circlePath);

    final fPath = Path()
      ..moveTo(w * 0.56, h * 1.02)
      ..lineTo(w * 0.56, h * 0.63)
      ..lineTo(w * 0.68, h * 0.63)
      ..lineTo(w * 0.70, h * 0.51)
      ..lineTo(w * 0.56, h * 0.51)
      ..lineTo(w * 0.56, h * 0.43)
      ..quadraticBezierTo(w * 0.56, h * 0.36, w * 0.63, h * 0.36)
      ..lineTo(w * 0.70, h * 0.36)
      ..lineTo(w * 0.70, h * 0.25)
      ..quadraticBezierTo(w * 0.66, h * 0.24, w * 0.60, h * 0.24)
      ..quadraticBezierTo(w * 0.43, h * 0.24, w * 0.43, h * 0.41)
      ..lineTo(w * 0.43, h * 0.51)
      ..lineTo(w * 0.32, h * 0.51)
      ..lineTo(w * 0.32, h * 0.63)
      ..lineTo(w * 0.43, h * 0.63)
      ..lineTo(w * 0.43, h * 1.02)
      ..close();

    canvas.drawPath(
      fPath,
      Paint()
        ..color = Colors.white
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
