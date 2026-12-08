import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

enum UpdateDownloadStatus {
  idle,
  fetchingUrl,
  downloading,
  readyToInstall,
  permissionRequired,
  error,
}

class AppUpdateDialog extends StatefulWidget {
  final String latestVersion;
  final String initialApkUrl;

  const AppUpdateDialog({
    super.key,
    required this.latestVersion,
    required this.initialApkUrl,
  });

  static bool isShowing = false;

  static Future<void> show(
    BuildContext context, {
    String latestVersion = '',
    String apkUrl = '',
  }) async {
    if (isShowing) return;
    isShowing = true;

    try {
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AppUpdateDialog(
          latestVersion: latestVersion,
          initialApkUrl: apkUrl,
        ),
      );
    } finally {
      isShowing = false;
    }
  }

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> with WidgetsBindingObserver {
  static const MethodChannel _channel = MethodChannel('com.sikkithu.app/core');

  UpdateDownloadStatus _status = UpdateDownloadStatus.idle;
  double _progress = 0.0;
  String _receivedMb = '0.0';
  String _totalMb = '0.0';
  String _errorMessage = '';
  String _currentApkUrl = '';
  String _downloadedFilePath = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentApkUrl = widget.initialApkUrl;
    if (_currentApkUrl.isEmpty) {
      _fetchLatestApkUrl();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // பயனர் Settings-ல் "Allow from this source" அனுமதி தந்துவிட்டு ஆப்பிற்கு திரும்பியதும் தானாக இன்ஸ்டால் செய்
    if (state == AppLifecycleState.resumed &&
        _status == UpdateDownloadStatus.permissionRequired &&
        _downloadedFilePath.isNotEmpty) {
      _checkPermissionAndInstall();
    }
  }

  Future<void> _fetchLatestApkUrl() async {
    setState(() => _status = UpdateDownloadStatus.fetchingUrl);
    try {
      final res = await http
          .get(Uri.parse('http://43.205.135.3:3000/api/sikkithu/version'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final url = (data['apkUrl'] ?? '').toString();
        if (mounted) {
          setState(() {
            _currentApkUrl = url;
            _status = UpdateDownloadStatus.idle;
          });
        }
      } else {
        if (mounted) setState(() => _status = UpdateDownloadStatus.idle);
      }
    } catch (_) {
      if (mounted) setState(() => _status = UpdateDownloadStatus.idle);
    }
  }

  Future<void> _startInAppDownload() async {
    if (_currentApkUrl.isEmpty) {
      await _fetchLatestApkUrl();
    }
    if (_currentApkUrl.isEmpty) {
      setState(() {
        _status = UpdateDownloadStatus.error;
        _errorMessage = 'ಡೌನ್‌ಲೋಡ್ ವಿಳಾಸ (APK URL) ಲಭ್ಯವಿಲ್ಲ. Chrome ಮೂಲಕ ಪ್ರಯತ್ನಿಸಿ.';
      });
      return;
    }

    setState(() {
      _status = UpdateDownloadStatus.downloading;
      _progress = 0.0;
      _receivedMb = '0.0';
      _totalMb = '0.0';
      _errorMessage = '';
    });

    http.Client? client;
    try {
      final request = http.Request('GET', Uri.parse(_currentApkUrl));
      client = http.Client();
      final response = await client.send(request);

      if (response.statusCode >= 400) {
        throw Exception('ಸರ್ವರ್ ದೋಷ: HTTP ${response.statusCode}');
      }

      final totalBytes = response.contentLength ?? 0;
      final dir = await getTemporaryDirectory();
      final apkFile = File('${dir.path}/sikkithu.apk');

      if (await apkFile.exists()) {
        try {
          await apkFile.delete();
        } catch (_) {}
      }

      final sink = apkFile.openWrite();
      int receivedBytes = 0;

      await for (final chunk in response.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0 && mounted) {
          setState(() {
            _progress = (receivedBytes / totalBytes).clamp(0.0, 1.0);
            _receivedMb = (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
            _totalMb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
          });
        }
      }

      await sink.flush();
      await sink.close();
      client.close();

      _downloadedFilePath = apkFile.path;

      if (mounted) {
        setState(() {
          _progress = 1.0;
          _status = UpdateDownloadStatus.readyToInstall;
        });
        // டவுன்லோட் முடிந்ததும் தானாகவே Package Installer-ஐ இயக்கு
        await _installApk();
      }
    } catch (e) {
      client?.close();
      if (mounted) {
        setState(() {
          _status = UpdateDownloadStatus.error;
          _errorMessage = 'ಡೌನ್‌ಲೋಡ್ ವಿಫಲವಾಗಿದೆ: $e';
        });
      }
    }
  }

  Future<void> _checkPermissionAndInstall() async {
    try {
      final bool canInstall = await _channel.invokeMethod<bool>('canInstallPackages') ?? false;
      if (canInstall) {
        await _installApk();
      }
    } catch (_) {}
  }

  Future<void> _installApk() async {
    if (_downloadedFilePath.isEmpty) return;
    try {
      final result = await _channel.invokeMethod('installApk', {
        'filePath': _downloadedFilePath,
      });

      if (result is Map && result['status'] == 'PERMISSION_REQUIRED') {
        if (mounted) {
          setState(() => _status = UpdateDownloadStatus.permissionRequired);
        }
      } else {
        if (mounted) {
          setState(() => _status = UpdateDownloadStatus.readyToInstall);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = UpdateDownloadStatus.error;
          _errorMessage = 'ಇನ್‌ಸ್ಟಾಲ್ ಮಾಡುವಲ್ಲಿ ದೋಷ: $e';
        });
      }
    }
  }

  Future<void> _openInstallSettings() async {
    try {
      await _channel.invokeMethod('openInstallPermissionSettings');
    } catch (e) {
      debugPrint('Error opening install settings: $e');
    }
  }

  Future<void> _launchBrowserDownload() async {
    if (_currentApkUrl.isEmpty) {
      await _fetchLatestApkUrl();
    }
    if (_currentApkUrl.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('APK download URL is not configured yet. Please try again later.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }
    try {
      final uri = Uri.parse(_currentApkUrl);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open browser: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: const Color(0xFF131E2F),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.system_update_rounded, color: Color(0xFF00E5FF), size: 28),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'App Update Required!',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  Text(
                    'ಹೊಸ ಅಪ್‌ಡೇಟ್ ಲಭ್ಯವಿದೆ',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),

            // வெர்ஷன் பேட்ஜ்
            if (widget.latestVersion.isNotEmpty)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    'Latest Version: v${widget.latestVersion}',
                    style: const TextStyle(
                      color: Color(0xFF00E5FF),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 16),

            // நிலை விவரம் / UI
            if (_status == UpdateDownloadStatus.fetchingUrl) ...[
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: CircularProgressIndicator(color: Color(0xFF00E5FF)),
                ),
              ),
              const Center(
                child: Text(
                  'ಇತ್ತೀಚಿನ APK ವಿವರಗಳನ್ನು ಪಡೆಯಲಾಗುತ್ತಿದೆ...',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
            ] else if (_status == UpdateDownloadStatus.downloading) ...[
              // Progress Bar
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF09111D),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'ಡೌನ್‌ಲೋಡ್ ಆಗುತ್ತಿದೆ...',
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${(_progress * 100).toInt()}%',
                          style: const TextStyle(
                            color: Color(0xFF00E5FF),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: _progress > 0 ? _progress : null,
                        backgroundColor: Colors.white12,
                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00E5FF)),
                        minHeight: 10,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$_receivedMb MB / $_totalMb MB',
                          style: const TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                        const Text(
                          'Fast GitHub Download',
                          style: TextStyle(color: Colors.white38, fontSize: 11),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ] else if (_status == UpdateDownloadStatus.readyToInstall) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: Colors.greenAccent, size: 28),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'ಡೌನ್‌ಲೋಡ್ ಪೂರ್ಣಗೊಂಡಿದೆ! Android ಇನ್‌ಸ್ಟಾಲರ್ ತೆರೆಯುತ್ತಿದೆ...',
                        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _installApk,
                icon: const Icon(Icons.install_mobile, color: Colors.black),
                label: const Text(
                  'ಇನ್‌ಸ್ಟಾಲ್ ಮಾಡಿ (Install Now)',
                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E5FF),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ] else if (_status == UpdateDownloadStatus.permissionRequired) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.security, color: Colors.amberAccent, size: 24),
                        SizedBox(width: 8),
                        Text(
                          'ಅನುಮತಿ ಅಗತ್ಯವಿದೆ (Permission Required)',
                          style: TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'ಆ್ಯಪ್ ಇನ್‌ಸ್ಟಾಲ್ ಮಾಡಲು "Allow from this source" ಅನುಮತಿಯನ್ನು ಆನ್ ಮಾಡಿ.',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: _openInstallSettings,
                      icon: const Icon(Icons.settings, size: 18),
                      label: const Text('ಸೆಟ್ಟಿಂಗ್ಸ್‌ನಲ್ಲಿ ಅನುಮತಿ ನೀಡಿ'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amberAccent,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (_status == UpdateDownloadStatus.error) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
                ),
                child: Text(
                  _errorMessage,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: _startInAppDownload,
                icon: const Icon(Icons.refresh),
                label: const Text('ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ (Retry)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E5FF),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ] else ...[
              // Idle state
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF09111D),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.2)),
                ),
                child: const Text(
                  'ಆ್ಯಪ್ ಬಳಸುವುದನ್ನು ಮುಂದುವರಿಸಲು ಹೊಸ ಆವೃತ್ತಿಯನ್ನು ಇನ್‌ಸ್ಟಾಲ್ ಮಾಡಿ. ಕೆಳಗಿನ ಬಟನ್ ಒತ್ತಿದರೆ ಆ್ಯಪ್‌ನಲ್ಲಿಯೇ ತಕ್ಷಣ ಡೌನ್‌ಲೋಡ್ ಆಗುತ್ತದೆ.',
                  style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),

              // 🚀 Primary Action: In-App Download & Auto-Install
              ElevatedButton.icon(
                onPressed: _startInAppDownload,
                icon: const Icon(Icons.download_rounded, color: Colors.black, size: 22),
                label: const Text(
                  'ಈಗಲೇ ಅಪ್‌ಡೇಟ್ ಮಾಡಿ (Update Now)',
                  style: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E5FF),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 4,
                ),
              ),
            ],

            const SizedBox(height: 12),

            // 🌐 Secondary Fallback: Chrome / External Browser
            OutlinedButton.icon(
              onPressed: _launchBrowserDownload,
              icon: const Icon(Icons.open_in_browser, color: Color(0xFF00E5FF), size: 18),
              label: const Text(
                'Chrome ಮೂಲಕ ಡೌನ್‌ಲೋಡ್ ಮಾಡಿ (Browser)',
                style: TextStyle(color: Color(0xFF00E5FF), fontSize: 13, fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: const Color(0xFF00E5FF).withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
