import 'package:dio/dio.dart';

class AppConfig {
  static String appName = 'Geenie-PACS';
  static String appTagline = 'प्राथमिक कृषि ऋण सहकारी समिति';
  static const String appVersion = '1.0.0';

  static const String liveApiUrl = 'https://risingayodhya.com/cp_backend/pacs-backend/api/index.php';
  static const String uploadsBaseUrl = 'https://risingayodhya.com/cp_backend/';

  static String loginBgUrl = '';
  static String outerBgUrl = '';
  static String appLogoUrl = '';
  static String supportHelpline = '';
  static String supportEmail = '';

  static String get baseUrl => liveApiUrl;

  static String resolveUploadUrl(String? path) {
    final raw = (path ?? '').trim();
    if (raw.isEmpty) return '';
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    return '$uploadsBaseUrl${raw.replaceFirst(RegExp(r'^/+'), '')}';
  }

  static Future<void> loadDynamicSettings() async {
    try {
      final dio = Dio(BaseOptions(
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
      ));
      final res = await dio.get(baseUrl, queryParameters: {'action': 'app-settings'});
      final data = res.data;
      if (data is Map && data['success'] == true && data['data'] is Map) {
        final d = Map<String, dynamic>.from(data['data'] as Map);
        if ((d['pacs_app_name'] ?? '').toString().trim().isNotEmpty) {
          appName = d['pacs_app_name'].toString().trim();
        }
        if ((d['pacs_app_tagline'] ?? '').toString().trim().isNotEmpty) {
          appTagline = d['pacs_app_tagline'].toString().trim();
        }
        if ((d['pacs_login_bg_image'] ?? '').toString().trim().isNotEmpty) {
          loginBgUrl = resolveUploadUrl(d['pacs_login_bg_image'].toString());
        }
        if ((d['pacs_outer_bg_image'] ?? '').toString().trim().isNotEmpty) {
          outerBgUrl = resolveUploadUrl(d['pacs_outer_bg_image'].toString());
        }
        if ((d['pacs_app_logo'] ?? '').toString().trim().isNotEmpty) {
          appLogoUrl = resolveUploadUrl(d['pacs_app_logo'].toString());
        }
        if ((d['pacs_support_helpline'] ?? '').toString().trim().isNotEmpty) {
          supportHelpline = d['pacs_support_helpline'].toString().trim();
        }
        if ((d['pacs_support_email'] ?? '').toString().trim().isNotEmpty) {
          supportEmail = d['pacs_support_email'].toString().trim();
        }
      }
    } catch (_) {
      // Keep local defaults on network error
    }
  }

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 15);
}
