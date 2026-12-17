import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class AppConfig {
  static String appName = 'Geenie-PACS';
  static String appTagline = 'प्राथमिक कृषि ऋण सहकारी समिति';
  static const String appVersion = '1.0.0';
  static const String appPackageName = 'com.geenie.pacs';

  static const String liveBackendRoot = 'https://risingayodhya.com/cp_backend/';
  static const String _localPathSuffix = '/CP-APPP/Geenei_Ecosystem/backend/';

  static bool get isLocal {
    if (kIsWeb) {
      final host = Uri.base.host.toLowerCase();
      return kDebugMode ||
          host == 'localhost' ||
          host == '127.0.0.1' ||
          host.startsWith('192.168.') ||
          host.startsWith('10.') ||
          Uri.base.path.contains('/CP-APPP/');
    }
    return kDebugMode;
  }

  static String get localBackendRoot {
    if (kIsWeb) {
      if (Uri.base.path.contains('/CP-APPP/')) {
        return '${Uri.base.origin}$_localPathSuffix';
      }
      return 'http://localhost$_localPathSuffix';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2$_localPathSuffix';
    }
    return 'http://localhost$_localPathSuffix';
  }

  static String get liveApiUrl => '${liveBackendRoot}pacs-backend/api/index.php';
  static String get localApiUrl => '${localBackendRoot}pacs-backend/api/index.php';
  static String get uploadsBaseUrl => isLocal ? localBackendRoot : liveBackendRoot;

  static String loginBgUrl = '${uploadsBaseUrl}assets/images/pacs_login_bg.jpg';
  static String outerBgUrl = '${uploadsBaseUrl}assets/images/pacs_outer_bg.jpg';
  static String appLogoUrl = '${uploadsBaseUrl}assets/images/pacs_app_logo.png';
  static String supportHelpline = '1800-180-2026';
  static String supportEmail = 'support@geenei.in';
  static String supportWhatsapp = '';
  static String supportHours = '24x7 पैक्स सहायता';
  static final ValueNotifier<int> settingsVersion = ValueNotifier<int>(0);

  static String get baseUrl => isLocal ? localApiUrl : liveApiUrl;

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
        if ((d['pacs_support_whatsapp'] ?? '').toString().trim().isNotEmpty) {
          supportWhatsapp = d['pacs_support_whatsapp'].toString().trim();
        }
        if ((d['pacs_support_hours'] ?? '').toString().trim().isNotEmpty) {
          supportHours = d['pacs_support_hours'].toString().trim();
        }
        settingsVersion.value++;
      }
    } catch (_) {
      // Keep local defaults on network error
    }
  }

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 15);
}
