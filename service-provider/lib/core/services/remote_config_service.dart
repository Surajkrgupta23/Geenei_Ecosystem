import 'dart:async';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';

/// Manages Firebase Remote Config with safe local defaults, instant startup
/// activation, background refresh, and real-time updates on Android.
class RemoteConfigService {
  RemoteConfigService._();

  static final ValueNotifier<int> configVersion = ValueNotifier<int>(0);

  static FirebaseRemoteConfig? _remoteConfig;
  static StreamSubscription<RemoteConfigUpdate>? _realtimeSub;
  static bool _initialized = false;
  static bool _listenersAttached = false;

  static const String keyMaintenanceMode = 'maintenance_mode';
  static const String keyMaintenanceMessage = 'maintenance_message';
  static const String keyForceUpdateRequired = 'force_update_required';
  static const String keyMinSupportedVersion = 'min_supported_version';
  static const String keyUpdateUrl = 'update_url';
  static const String keyAnnouncementEnabled = 'announcement_banner_enabled';
  static const String keyAnnouncementText = 'announcement_banner_text';
  static const String keyApiBaseUrlOverride = 'api_base_url_override';
  static const String keySupportHelpline = 'support_helpline';
  static const String keySupportEmail = 'support_email';
  static const String keySupportWhatsapp = 'support_whatsapp';
  static const String keySupportHours = 'support_hours';
  static const String keyEnableAnalytics = 'enable_analytics';
  static const String keyEnablePerformance = 'enable_performance_monitoring';
  static const String keyStatusRefreshSeconds = 'status_refresh_seconds';

  static final Map<String, Object> _defaults = <String, Object>{
    keyMaintenanceMode: false,
    keyMaintenanceMessage:
        'सिस्टम रखरखाव कार्य चल रहा है। कृपया कुछ समय बाद पुनः प्रयास करें।',
    keyForceUpdateRequired: false,
    keyMinSupportedVersion: '1.0.0',
    keyUpdateUrl: '',
    keyAnnouncementEnabled: false,
    keyAnnouncementText: '',
    keyApiBaseUrlOverride: '',
    keySupportHelpline: '',
    keySupportEmail: '',
    keySupportWhatsapp: '',
    keySupportHours: '',
    keyEnableAnalytics: true,
    keyEnablePerformance: true,
    keyStatusRefreshSeconds: 30,
  };

  /// Initialize Remote Config without blocking UI startup.
  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final rc = FirebaseRemoteConfig.instance;
      _remoteConfig = rc;

      await rc.setDefaults(_defaults);
      await rc.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 8),
          minimumFetchInterval:
              kDebugMode ? const Duration(minutes: 1) : const Duration(hours: 1),
        ),
      );

      // Apply cached fetched config immediately, then refresh in background.
      await rc.activate().catchError((_) => false);
      _notifyListeners();

      if (!kIsWeb && !_listenersAttached) {
        _listenersAttached = true;
        _realtimeSub = rc.onConfigUpdated.listen(
          (RemoteConfigUpdate event) async {
            try {
              final activated = await rc.activate();
              if (activated || event.updatedKeys.isNotEmpty) {
                debugPrint(
                  '[RemoteConfigService] Real-time update activated: ${event.updatedKeys}',
                );
                _notifyListeners();
              }
            } catch (e) {
              debugPrint('[RemoteConfigService] Realtime activate error: $e');
            }
          },
          onError: (Object err) {
            debugPrint('[RemoteConfigService] Realtime listener error: $err');
          },
        );
      }

      unawaited(refreshInBackground());
    } catch (e) {
      debugPrint('[RemoteConfigService] Initialization error: $e');
    }
  }

  /// Fetch and activate latest Remote Config values safely with timeout protection.
  static Future<bool> refreshInBackground() async {
    try {
      final rc = _remoteConfig ?? FirebaseRemoteConfig.instance;
      final updated =
          await rc.fetchAndActivate().timeout(const Duration(seconds: 8));
      _notifyListeners();
      debugPrint('[RemoteConfigService] fetchAndActivate updated=$updated');
      return updated;
    } catch (e) {
      debugPrint('[RemoteConfigService] Background refresh skipped: $e');
      return false;
    }
  }

  static void _notifyListeners() {
    configVersion.value = configVersion.value + 1;
  }

  static bool _getBool(String key, bool fallback) {
    try {
      return _remoteConfig?.getBool(key) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  static String _getString(String key, String fallback) {
    try {
      final val = _remoteConfig?.getString(key).trim() ?? '';
      return val.isNotEmpty ? val : fallback;
    } catch (_) {
      return fallback;
    }
  }

  static int _getInt(String key, int fallback) {
    try {
      final val = _remoteConfig?.getInt(key);
      return (val != null && val > 0) ? val : fallback;
    } catch (_) {
      return fallback;
    }
  }

  static bool get maintenanceMode => _getBool(keyMaintenanceMode, false);

  static String get maintenanceMessage => _getString(
        keyMaintenanceMessage,
        _defaults[keyMaintenanceMessage] as String,
      );

  static bool get forceUpdateRequired => _getBool(keyForceUpdateRequired, false);

  static String get minSupportedVersion => _getString(keyMinSupportedVersion, '1.0.0');

  static String get updateUrl =>
      _getString(keyUpdateUrl, AppConfig.backendRootUrl);

  static bool get announcementEnabled =>
      _getBool(keyAnnouncementEnabled, false) && announcementText.isNotEmpty;

  static String get announcementText => _getString(keyAnnouncementText, '');

  static String get apiBaseUrlOverride => _getString(keyApiBaseUrlOverride, '');

  static String get supportHelpline => _getString(keySupportHelpline, '');

  static String get supportEmail => _getString(keySupportEmail, '');

  static String get supportWhatsapp => _getString(keySupportWhatsapp, '');

  static String get supportHours => _getString(keySupportHours, '');

  static bool get enableAnalytics => _getBool(keyEnableAnalytics, true);

  static bool get enablePerformanceMonitoring => _getBool(keyEnablePerformance, true);

  static int get statusRefreshSeconds => _getInt(keyStatusRefreshSeconds, 30);

  /// Returns true if [currentVersion] is strictly lower than [minimumVersion].
  static bool isVersionBelowMinimum(String currentVersion, String minimumVersion) {
    final curr = _parseSemVer(currentVersion);
    final min = _parseSemVer(minimumVersion);
    for (int i = 0; i < 3; i++) {
      if (curr[i] < min[i]) return true;
      if (curr[i] > min[i]) return false;
    }
    return false;
  }

  static List<int> _parseSemVer(String raw) {
    final clean = raw.split('+').first.split('-').first.trim();
    final parts = clean.split('.');
    return List<int>.generate(3, (i) {
      if (i >= parts.length) return 0;
      return int.tryParse(parts[i].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    });
  }

  static Future<void> dispose() async {
    await _realtimeSub?.cancel();
    _realtimeSub = null;
  }
}
