import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_in_app_messaging/firebase_in_app_messaging.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

@pragma('vm:entry-point')
Future<void> _pacsBackgroundMessageHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

class AppFirebaseService {
  AppFirebaseService._();

  static const MethodChannel _nativeNotifChannel =
      MethodChannel('com.geenei.pacs/notifications');

  static bool _coreInitialized = false;
  static bool _deferredInitialized = false;
  static String? fcmToken;

  static FirebaseAnalytics? _analytics;
  static FirebaseAnalyticsObserver? _observer;
  static FirebasePerformance? _performance;
  static FirebaseInAppMessaging? _inAppMessaging;

  static List<NavigatorObserver> get navigatorObservers {
    if (kIsWeb || (!_coreInitialized && Firebase.apps.isEmpty) || _observer == null) {
      return const <NavigatorObserver>[];
    }
    return <NavigatorObserver>[_observer!];
  }

  static Future<void> initializeCore() async {
    if (_coreInitialized) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }

      if (!kIsWeb) {
        try {
          _analytics = FirebaseAnalytics.instance;
          _observer = FirebaseAnalyticsObserver(analytics: _analytics!);
          _performance = FirebasePerformance.instance;
        } catch (e) {
          debugPrint('[PacsFirebase] Analytics/Perf init skipped: $e');
        }
        FirebaseMessaging.onBackgroundMessage(_pacsBackgroundMessageHandler);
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
      debugPrint('[PacsFirebase] Core init failed: $e\n$stack');
    }
  }

  static Future<void> initializeDeferred() async {
    if (_deferredInitialized) return;
    _deferredInitialized = true;
    try {
      await initializeCore();

      // 1. Request Notification permission & init FCM FIRST (do not block behind Remote Config)
      await _initMessaging();

      // 2. Analytics & Performance
      await _analytics?.setAnalyticsCollectionEnabled(true);
      await _performance?.setPerformanceCollectionEnabled(true);
      await _analytics?.logAppOpen();

      // 3. In-App Messaging
      if (!kIsWeb) {
        _inAppMessaging ??= FirebaseInAppMessaging.instance;
        await _inAppMessaging?.setAutomaticDataCollectionEnabled(true);
        await _inAppMessaging?.triggerEvent('app_launch');
      }

      // 4. Remote Config (non-blocking)
      unawaited(() async {
        try {
          final rc = FirebaseRemoteConfig.instance;
          await rc.setConfigSettings(RemoteConfigSettings(
            fetchTimeout: const Duration(seconds: 10),
            minimumFetchInterval: const Duration(hours: 1),
          ));
          await rc.fetchAndActivate();
        } catch (e) {
          debugPrint('[PacsFirebase] RemoteConfig skipped: $e');
        }
      }());
    } catch (e, stack) {
      debugPrint('[PacsFirebase] Deferred init failed: $e\n$stack');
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
        unawaited(messaging.subscribeToTopic('all_pacs'));
      }

      FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
        final title = message.notification?.title ?? message.data['title']?.toString() ?? 'Geenie-PACS';
        final body = message.notification?.body ?? message.data['body']?.toString() ?? '';
        final type = message.data['type']?.toString() ?? 'general';
        unawaited(logEvent('push_notification_received', parameters: {
          'type': type,
          'foreground': 1,
        }));
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android && (title.isNotEmpty || body.isNotEmpty)) {
          try {
            await _nativeNotifChannel.invokeMethod('showNotification', {
              'title': title,
              'body': body,
            });
          } catch (_) {}
        }
      });
    } catch (e) {
      debugPrint('[PacsFirebase] Messaging init skipped: $e');
    }
  }

  static Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    try {
      await _analytics?.logEvent(name: name, parameters: parameters);
    } catch (_) {}
  }
}
