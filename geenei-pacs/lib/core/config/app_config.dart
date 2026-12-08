class AppConfig {
  static const String appName = 'Geenie-PACS';
  static const String appTagline = 'प्राथमिक कृषि ऋण सहकारी समिति';
  static const String appVersion = '1.0.0';

  static const String liveApiUrl = 'https://risingayodhya.com/cp_backend/pacs-backend/api/index.php';
  static const String uploadsBaseUrl = 'https://risingayodhya.com/cp_backend/';

  static String get baseUrl => liveApiUrl;

  static String resolveUploadUrl(String? path) {
    final raw = (path ?? '').trim();
    if (raw.isEmpty) return '';
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    return '$uploadsBaseUrl${raw.replaceFirst(RegExp(r'^/+'), '')}';
  }

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 15);
}
