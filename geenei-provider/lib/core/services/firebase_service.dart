import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_in_app_messaging/firebase_in_app_messaging.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../../firebase_options.dart';
import 'remote_config_service.dart';

/// Unified, performance-optimized manager for Firebase Core, Analytics,
/// Crashlytics, Performance Monitoring, Remote Config, and In-App Messaging.
class AppFirebaseService {
  AppFirebaseService._();

  static bool _coreInitialized = false;
  static bool _deferredInitialized = false;
  static DateTime? _lastForegroundTriggerAt;

  static FirebaseAnalytics? _analytics;
  static FirebaseAnalyticsObserver? _observer;
  static FirebasePerformance? _performance;
  static FirebaseInAppMessaging? _inAppMessaging;

  /// Route observer automatically logging screen_view events across navigation.
  static FirebaseAnalyticsObserver get analyticsObserver {
    _analytics ??= FirebaseAnalytics.instance;
    _observer ??= FirebaseAnalyticsObserver(analytics: _analytics!);
    return _observer!;
  }

  /// Safe list of NavigatorObservers for MaterialApp (no-op in isolated unit tests).
  static List<NavigatorObserver> get navigatorObservers {
    if (!_coreInitialized && Firebase.apps.isEmpty) {
      return const <NavigatorObserver>[];
    }
    return <NavigatorObserver>[analyticsObserver];
  }

  /// Fast startup initialization before runApp(). Keeps Crashlytics hooks active immediately.
  static Future<void> initializeCore() async {
    if (_coreInitialized) return;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }

      _analytics = FirebaseAnalytics.instance;
      _observer = FirebaseAnalyticsObserver(analytics: _analytics!);
      _performance = FirebasePerformance.instance;

      if (!kIsWeb) {
        await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
        FlutterError.onError = (FlutterErrorDetails details) {
          FlutterError.presentError(details);
          FirebaseCrashlytics.instance.recordFlutterFatalError(details);
        };
        PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
          FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
          return true;
        };
      }

      _coreInitialized = true;
    } catch (e, stack) {
      debugPrint('[AppFirebaseService] Core init failed: $e\n$stack');
    }
  }

  /// Deferred non-blocking initialization after first UI frame renders.
  static Future<void> initializeDeferred() async {
    if (_deferredInitialized) return;
    _deferredInitialized = true;

    try {
      await initializeCore();

      // Initialize Remote Config (activates cache first, refreshes async).
      await RemoteConfigService.initialize();

      // Apply remote toggles dynamically without blocking startup.
      if (RemoteConfigService.enableAnalytics) {
        await _analytics?.setAnalyticsCollectionEnabled(true);
      } else {
        await _analytics?.setAnalyticsCollectionEnabled(false);
      }

      if (!kIsWeb) {
        await _performance?.setPerformanceCollectionEnabled(
          RemoteConfigService.enablePerformanceMonitoring,
        );

        _inAppMessaging = FirebaseInAppMessaging.instance;
        await _inAppMessaging?.setAutomaticDataCollectionEnabled(true);
        await _inAppMessaging?.setMessagesSuppressed(false);
      }

      // Log initial launch + on_foreground for FIAM & Analytics.
      await logEvent('app_launch', parameters: {
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      });
      await triggerForegroundEvent(force: true);
    } catch (e, stack) {
      debugPrint('[AppFirebaseService] Deferred init failed: $e');
      recordNonFatalError(e, stack, reason: 'firebase_deferred_init_failed');
    }
  }

  /// Fires both Firebase Analytics and Firebase In-App Messaging `on_foreground` event.
  /// Debounced by 3 seconds so system permission dialogs don't cause duplicate bursts.
  static Future<void> triggerForegroundEvent({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _lastForegroundTriggerAt != null &&
        now.difference(_lastForegroundTriggerAt!) < const Duration(seconds: 3)) {
      return;
    }
    _lastForegroundTriggerAt = now;

    await logEvent('on_foreground');
    await triggerInAppEvent('on_foreground');
  }

  /// Trigger an event for Firebase In-App Messaging campaigns (Android/iOS only).
  static Future<void> triggerInAppEvent(String eventName) async {
    if (kIsWeb || !_coreInitialized || eventName.trim().isEmpty) return;
    try {
      final clean = _sanitizeName(eventName);
      _inAppMessaging ??= FirebaseInAppMessaging.instance;
      await _inAppMessaging!.triggerEvent(clean);
      debugPrint('[AppFirebaseService] FIAM event triggered: $clean');
    } catch (e) {
      debugPrint('[AppFirebaseService] FIAM trigger skipped ($eventName): $e');
    }
  }

  /// Log sanitized custom Analytics event (non-blocking, failure-safe).
  static Future<void> logEvent(
    String name, {
    Map<String, Object>? parameters,
  }) async {
    try {
      if (!_coreInitialized) return;
      if (!RemoteConfigService.enableAnalytics) return;

      final cleanName = _sanitizeName(name);
      final sanitizedParams = _sanitizeParameters(parameters);
      _analytics ??= FirebaseAnalytics.instance;
      await _analytics!.logEvent(
        name: cleanName,
        parameters: sanitizedParams,
      );
    } catch (e) {
      debugPrint('[AppFirebaseService] Analytics logEvent skipped ($name): $e');
    }
  }

  /// Record non-fatal exceptions and API errors to Crashlytics.
  static Future<void> recordNonFatalError(
    Object error,
    StackTrace? stack, {
    String? reason,
    Map<String, Object>? context,
  }) async {
    if (kIsWeb || !_coreInitialized) return;
    try {
      final crashlytics = FirebaseCrashlytics.instance;
      if (context != null) {
        for (final entry in context.entries) {
          final key = _sanitizeName(entry.key);
          final val = entry.value.toString();
          await crashlytics.setCustomKey(
            key,
            val.length > 100 ? val.substring(0, 100) : val,
          );
        }
      }
      await crashlytics.recordError(
        error,
        stack ?? StackTrace.current,
        reason: reason,
        fatal: false,
      );
    } catch (e) {
      debugPrint('[AppFirebaseService] Crashlytics recordError skipped: $e');
    }
  }

  /// Attach custom diagnostic log line to next crash/non-fatal report.
  static Future<void> logCrashMessage(String message) async {
    if (kIsWeb || !_coreInitialized || message.trim().isEmpty) return;
    try {
      await FirebaseCrashlytics.instance.log(message);
    } catch (_) {}
  }

  /// Sync partner identity & segmentation properties across Analytics & Crashlytics.
  static Future<void> syncUserContext(Map<String, dynamic>? provider) async {
    if (!_coreInitialized || provider == null || provider.isEmpty) return;
    try {
      final id = provider['id']?.toString().trim() ?? '';
      final status =
          provider['verification_status']?.toString().trim() ?? 'pending';
      final city = (provider['district_name'] ?? provider['city'] ?? '')
          .toString()
          .trim();
      final category =
          provider['category']?.toString().split(',').first.trim() ?? '';
      final pacsName = provider['pacs_name']?.toString().trim() ?? '';

      final userSegment = status == 'verified' ? 'verified_partner' : 'onboarding_partner';

      _analytics ??= FirebaseAnalytics.instance;
      if (id.isNotEmpty) {
        await _analytics!.setUserId(id: 'provider_$id');
      }
      await _analytics!.setUserProperty(
        name: 'verification_status',
        value: _clipProperty(status),
      );
      await _analytics!.setUserProperty(
        name: 'partner_segment',
        value: userSegment,
      );
      if (city.isNotEmpty) {
        await _analytics!.setUserProperty(name: 'city', value: _clipProperty(city));
      }
      if (category.isNotEmpty) {
        await _analytics!.setUserProperty(
          name: 'primary_category',
          value: _clipProperty(category),
        );
      }

      if (!kIsWeb) {
        final crashlytics = FirebaseCrashlytics.instance;
        if (id.isNotEmpty) {
          await crashlytics.setUserIdentifier('provider_$id');
          await crashlytics.setCustomKey('provider_id', id);
        }
        await crashlytics.setCustomKey('verification_status', status);
        if (pacsName.isNotEmpty) {
          await crashlytics.setCustomKey('pacs_name', _clipProperty(pacsName));
        }
      }
    } catch (e) {
      debugPrint('[AppFirebaseService] syncUserContext skipped: $e');
    }
  }

  /// Clear user identity on logout while keeping anonymous crash diagnostics intact.
  static Future<void> clearUserContext() async {
    if (!_coreInitialized) return;
    try {
      _analytics ??= FirebaseAnalytics.instance;
      await _analytics!.setUserId(id: null);
      await _analytics!.setUserProperty(name: 'partner_segment', value: 'guest');
      if (!kIsWeb) {
        await FirebaseCrashlytics.instance.setUserIdentifier('');
        await FirebaseCrashlytics.instance.setCustomKey('provider_id', '');
      }
    } catch (_) {}
  }

  /// Start a custom Firebase Performance trace safely.
  static Future<Trace?> startTrace(String name) async {
    if (!_coreInitialized || !RemoteConfigService.enablePerformanceMonitoring) {
      return null;
    }
    try {
      _performance ??= FirebasePerformance.instance;
      final trace = _performance!.newTrace(_sanitizeName(name));
      await trace.start();
      return trace;
    } catch (e) {
      debugPrint('[AppFirebaseService] startTrace skipped ($name): $e');
      return null;
    }
  }

  /// Stop a custom Firebase Performance trace safely.
  static Future<void> stopTrace(
    Trace? trace, {
    Map<String, String>? attributes,
    Map<String, int>? metrics,
  }) async {
    if (trace == null) return;
    try {
      if (attributes != null) {
        for (final entry in attributes.entries) {
          final k = _sanitizeName(entry.key);
          final v = entry.value;
          trace.putAttribute(k, v.length > 100 ? v.substring(0, 100) : v);
        }
      }
      if (metrics != null) {
        for (final entry in metrics.entries) {
          trace.setMetric(_sanitizeName(entry.key), entry.value);
        }
      }
      await trace.stop();
    } catch (_) {}
  }

  static String _sanitizeName(String raw) {
    var clean = raw.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
    if (clean.isEmpty) clean = 'event';
    if (!RegExp(r'^[a-zA-Z]').hasMatch(clean)) {
      clean = 'e_$clean';
    }
    return clean.length > 40 ? clean.substring(0, 40) : clean;
  }

  static String _clipProperty(String raw) {
    final trimmed = raw.trim();
    return trimmed.length > 36 ? trimmed.substring(0, 36) : trimmed;
  }

  static Map<String, Object>? _sanitizeParameters(Map<String, Object>? params) {
    if (params == null || params.isEmpty) return null;
    final clean = <String, Object>{};
    for (final entry in params.entries) {
      final k = _sanitizeName(entry.key);
      final val = entry.value;
      if (val is num) {
        clean[k] = val;
      } else if (val is bool) {
        clean[k] = val ? 1 : 0;
      } else {
        final s = val.toString();
        clean[k] = s.length > 100 ? s.substring(0, 100) : s;
      }
    }
    return clean;
  }
}
