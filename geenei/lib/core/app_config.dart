import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class AppConfig {
  static const String _liveBackendRoot = 'https://risingayodhya.com/cp_backend';
  static const String _localPathSuffix = '/CP-APPP/Geenei_Ecosystem/backend';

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

  static String get _backendRoot {
    if (!isLocal) return _liveBackendRoot;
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

  static String get baseUrl => '$_backendRoot/services_backend/api/index.php';
  static String get imageBaseUrl => '$_backendRoot/';
  static const String appPackageName = 'com.geenie.customer';

  static String appName = 'Geenei';
  static String appTagline = 'आपका विश्वसनीय सेवा साथी • Manpower Service Platform';
  static String appLogoPath = 'assets/images/app_logo.png';
  static String loginBgPath = 'assets/images/customer_login_bg.webp';
  static String registerBgPath = 'assets/images/register_bg.webp';
  static String supportHelpline = '1800-202-5555';
  static String supportEmail = 'support@geenei.in';
  static String supportWhatsapp = '';
  static String supportHours = '24x7 ग्राहक सहायता';
  static String termsText =
      '1. Geenei प्लेटफॉर्म पर दी गई सेवाएं सत्यापित सेवा साथियों द्वारा प्रदान की जाती हैं।\n\n'
      '2. बुकिंग कन्फर्म करने के बाद सेवा के समय सही पता और Start OTP साझा करना अनिवार्य है।\n\n'
      '3. सेवा शुल्क और GST बुकिंग के समय दिखाए गए रेट कार्ड के अनुसार लागू होंगे।\n\n'
      '4. आपका मोबाइल नंबर और लोकेशन केवल सेवा प्रदाता को असाइन करने व लाइव ट्रैकिंग के लिए उपयोग की जाएगी।';

  static String get appLogoUrl => resolveImageUrl(appLogoPath);
  static String get loginBgUrl => resolveImageUrl(loginBgPath);
  static String get registerBgUrl => resolveImageUrl(registerBgPath);

  static Future<void> loadDynamicSettings() async {
    try {
      final res = await ApiService.get('app-settings');
      if (res['success'] == true && res['data'] is Map) {
        final d = Map<String, dynamic>.from(res['data'] as Map);
        if ((d['customer_app_name'] ?? '').toString().trim().isNotEmpty) {
          appName = d['customer_app_name'].toString().trim();
        }
        if ((d['customer_app_tagline'] ?? '').toString().trim().isNotEmpty) {
          appTagline = d['customer_app_tagline'].toString().trim();
        }
        if ((d['customer_login_bg_image'] ?? '').toString().trim().isNotEmpty) {
          loginBgPath = d['customer_login_bg_image'].toString().trim();
        }
        if ((d['customer_register_bg_image'] ?? '').toString().trim().isNotEmpty) {
          registerBgPath = d['customer_register_bg_image'].toString().trim();
        }
        if ((d['customer_app_logo'] ?? '').toString().trim().isNotEmpty) {
          appLogoPath = d['customer_app_logo'].toString().trim();
        }
        if ((d['customer_terms_text'] ?? '').toString().trim().isNotEmpty) {
          termsText = d['customer_terms_text'].toString().trim();
        }
        if ((d['customer_support_helpline'] ?? '').toString().trim().isNotEmpty) {
          supportHelpline = d['customer_support_helpline'].toString().trim();
        }
        if ((d['customer_support_email'] ?? '').toString().trim().isNotEmpty) {
          supportEmail = d['customer_support_email'].toString().trim();
        }
        if ((d['customer_support_whatsapp'] ?? '').toString().trim().isNotEmpty) {
          supportWhatsapp = d['customer_support_whatsapp'].toString().trim();
        }
        if ((d['customer_support_hours'] ?? '').toString().trim().isNotEmpty) {
          supportHours = d['customer_support_hours'].toString().trim();
        }
      }
    } catch (_) {
      // Keep default backend URLs on network failure
    }
  }

  static String resolveImageUrl(String rawPath) {
    final trimmed = rawPath.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final clean = trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
    if (kIsWeb) {
      return '$baseUrl?action=media&file=${Uri.encodeComponent(clean)}';
    }
    return '$imageBaseUrl$clean';
  }

  static const Color primaryColor = Color(0xFFFF5E00);
  static const Color softOrange = Color(0xFFFFF0E6);
  static const Color blueColor = Color(0xFF1E3A8A);
  static const Color darkColor = Color(0xFF0F172A);
  static const Color bgColor = Color(0xFFF8FAFC);
  static const Color successGreen = Color(0xFF10B981);
}
