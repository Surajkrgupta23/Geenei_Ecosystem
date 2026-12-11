import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../network/api_client.dart';
import '../services/remote_config_service.dart';

class AppConfig {
  static String appName = 'Geenei';
  static String appTagline = 'आपका विश्वसनीय सेवा साथी';
  static const String appVersion = '2.0.0';
  static const String environment = 'prod';
  static const String appPackageName = 'com.geenei.serviceprovider';
  static const String osmUserAgent = 'GeeneiProvider/2.0 (com.geenei.serviceprovider)';

  // Single Live & Local Backend Config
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

  static String get liveBaseUrl => '${liveBackendRoot}provider_backend/api/index.php';
  static String get localBaseUrl => '${localBackendRoot}provider_backend/api/index.php';

  static String get backendRoot {
    final root = isLocal ? localBackendRoot : liveBackendRoot;
    return root.endsWith('/') ? root.substring(0, root.length - 1) : root;
  }

  static String get baseUrl {
    if (isLocal) {
      return localBaseUrl;
    }

    final remoteOverride = RemoteConfigService.apiBaseUrlOverride;
    if (remoteOverride.startsWith('http://') || remoteOverride.startsWith('https://')) {
      return remoteOverride;
    }

    return liveBaseUrl;
  }

  /// Root URL derived from the active [baseUrl] configuration.
  static String get backendRootUrl {
    final clean = baseUrl.replaceFirst(RegExp(r'api/index\.php/?$'), '');
    return clean.endsWith('/') ? clean : '$clean/';
  }

  /// Apply Firebase Remote Config values without requiring an APK update.
  static void applyRemoteConfigOverrides() {
    ApiClient.syncBaseUrl();

    if (RemoteConfigService.supportHelpline.isNotEmpty) {
      supportHelpline = RemoteConfigService.supportHelpline;
    }
    if (RemoteConfigService.supportEmail.isNotEmpty) {
      supportEmail = RemoteConfigService.supportEmail;
    }
    if (RemoteConfigService.supportWhatsapp.isNotEmpty) {
      supportWhatsapp = RemoteConfigService.supportWhatsapp;
    }
    if (RemoteConfigService.supportHours.isNotEmpty) {
      supportHours = RemoteConfigService.supportHours;
    }
  }

  /// Normalize local asset URLs for web so phones on LAN load from server IP instead of localhost
  static String normalizeAssetUrl(String url) {
    if (url.isEmpty) return url;
    if (kIsWeb) {
      final origin = Uri.base.origin;
      if (url.contains('localhost')) {
        return url.replaceFirst('http://localhost', origin).replaceFirst('https://localhost', origin);
      }
      if (url.contains('127.0.0.1')) {
        return url.replaceFirst('http://127.0.0.1', origin).replaceFirst('https://127.0.0.1', origin);
      }
    }
    return url;
  }

  /// Build a network-only background DecorationImage with no local asset fallback.
  static DecorationImage? networkBgDecorationImage(String rawUrl) {
    final url = normalizeAssetUrl(rawUrl.trim());
    if (!url.startsWith('http://') && !url.startsWith('https://')) return null;
    return DecorationImage(
      image: NetworkImage(url),
      fit: BoxFit.fill,
      alignment: Alignment.topCenter,
    );
  }

  // Dynamic Full Asset Paths derived from [backendRootUrl] (overridden by API/Remote Config)
  static String appLogoUrl = '${backendRootUrl}assets/images/app_logo.webp';
  static String loginBgUrl = '${backendRootUrl}assets/images/login_bg.webp';
  static String registerBgUrl = '${backendRootUrl}assets/images/register_bg.webp';

  // Dynamic Partner Support & Helpline from Database / Remote Config
  static String supportHelpline = '1800-202-5555';
  static String supportEmail = 'support@geenei.in';
  static String supportWhatsapp = '+919876543210';
  static String supportHours = '24x7 सेवा साथी सहायता';

  static const Duration connectTimeout = Duration(seconds: 25);
  static const Duration receiveTimeout = Duration(seconds: 25);

  /// Fetch dynamic settings and full asset paths from backend API
  static Future<void> loadDynamicSettings() async {
    applyRemoteConfigOverrides();
    try {
      final response = await ApiClient.dio.get(
        '',
        queryParameters: {'action': 'app_settings'},
      );
      final data = response.data;
      if (data != null && data['success'] == true && data['data'] is Map) {
        final Map<String, dynamic> s = Map<String, dynamic>.from(data['data']);
        if (s['app_name'] != null && s['app_name'].toString().isNotEmpty) {
          appName = s['app_name'].toString();
        }
        if (s['app_tagline'] != null && s['app_tagline'].toString().isNotEmpty) {
          appTagline = s['app_tagline'].toString();
        }
        if (s['app_logo'] != null && s['app_logo'].toString().isNotEmpty) {
          appLogoUrl = normalizeAssetUrl(s['app_logo'].toString());
        }
        if (s['login_bg_image'] != null && s['login_bg_image'].toString().isNotEmpty) {
          loginBgUrl = normalizeAssetUrl(s['login_bg_image'].toString());
        }
        if (s['register_bg_image'] != null && s['register_bg_image'].toString().isNotEmpty) {
          registerBgUrl = normalizeAssetUrl(s['register_bg_image'].toString());
        }
        if (s['support_helpline'] != null && s['support_helpline'].toString().isNotEmpty) {
          supportHelpline = s['support_helpline'].toString();
        }
        if (s['support_email'] != null && s['support_email'].toString().isNotEmpty) {
          supportEmail = s['support_email'].toString();
        }
        if (s['support_whatsapp'] != null && s['support_whatsapp'].toString().isNotEmpty) {
          supportWhatsapp = s['support_whatsapp'].toString();
        }
        if (s['support_hours'] != null && s['support_hours'].toString().isNotEmpty) {
          supportHours = s['support_hours'].toString();
        }
      }
      // Allow Remote Config emergency overrides even after API load if set
      applyRemoteConfigOverrides();
    } catch (_) {
      // Fallback to defaults / Remote Config
      applyRemoteConfigOverrides();
    }
  }
}
