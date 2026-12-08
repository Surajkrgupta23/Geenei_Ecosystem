import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_in_app_messaging/firebase_in_app_messaging.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../firebase_options.dart';

@pragma('vm:entry-point')
Future<void> _customerBackgroundMessageHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    }
  } catch (_) {}
}

class AppFirebaseService {
  AppFirebaseService._();

  static bool _coreInitialized = false;
  static bool _deferredInitialized = false;
  static String? fcmToken;

  static FirebaseAnalytics? _analytics;
  static FirebaseAnalyticsObserver? _observer;
  static FirebasePerformance? _performance;
  static FirebaseInAppMessaging? _inAppMessaging;

  static List<NavigatorObserver> get navigatorObservers {
    if (!_coreInitialized && Firebase.apps.isEmpty) {
      return const <NavigatorObserver>[];
    }
    _analytics ??= FirebaseAnalytics.instance;
    _observer ??= FirebaseAnalyticsObserver(analytics: _analytics!);
    return <NavigatorObserver>[_observer!];
  }

  static Future<void> initializeCore() async {
    if (_coreInitialized) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      }
      _analytics = FirebaseAnalytics.instance;
      _observer = FirebaseAnalyticsObserver(analytics: _analytics!);
      _performance = FirebasePerformance.instance;

      if (!kIsWeb) {
        FirebaseMessaging.onBackgroundMessage(_customerBackgroundMessageHandler);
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
      debugPrint('[GeeneiFirebase] Core init failed: $e\n$stack');
    }
  }

  static Future<void> initializeDeferred() async {
    if (_deferredInitialized) return;
    _deferredInitialized = true;
    try {
      await initializeCore();

      // Remote Config
      try {
        final rc = FirebaseRemoteConfig.instance;
        await rc.setConfigSettings(RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: const Duration(hours: 1),
        ));
        await rc.fetchAndActivate();
      } catch (e) {
        debugPrint('[GeeneiFirebase] RemoteConfig skipped: $e');
      }

      // Analytics & Performance
      await _analytics?.setAnalyticsCollectionEnabled(true);
      await _performance?.setPerformanceCollectionEnabled(true);
      await _analytics?.logAppOpen();

      // In-App Messaging
      if (!kIsWeb) {
        _inAppMessaging ??= FirebaseInAppMessaging.instance;
        await _inAppMessaging?.setAutomaticDataCollectionEnabled(true);
        await _inAppMessaging?.triggerEvent('app_launch');
      }

      // FCM Messaging
      await _initMessaging();
    } catch (e, stack) {
      debugPrint('[GeeneiFirebase] Deferred init failed: $e\n$stack');
      if (!kIsWeb) {
        unawaited(FirebaseCrashlytics.instance.recordError(e, stack, reason: 'deferred_init'));
      }
    }
  }

  static Future<void> _initMessaging() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(alert: true, badge: true, sound: true);
      unawaited(logEvent('notification_permission_status', parameters: {
        'status': settings.authorizationStatus.name,
      }));

      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        fcmToken = token;
      }
      messaging.onTokenRefresh.listen((newToken) {
        if (newToken.isNotEmpty) fcmToken = newToken;
      });

      if (!kIsWeb) {
        unawaited(messaging.subscribeToTopic('all_users'));
        unawaited(messaging.subscribeToTopic('all_customers'));
      }

      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final type = message.data['type']?.toString() ?? 'general';
        unawaited(logEvent('push_notification_received', parameters: {
          'type': type,
          'foreground': 1,
        }));
      });
    } catch (e) {
      debugPrint('[GeeneiFirebase] Messaging init skipped: $e');
    }
  }

  static Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    try {
      await _analytics?.logEvent(name: name, parameters: parameters);
    } catch (_) {}
  }
}
