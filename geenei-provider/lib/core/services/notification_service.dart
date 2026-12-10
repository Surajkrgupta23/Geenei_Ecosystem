import 'dart:async';
import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../firebase_options.dart';
import '../constants/api_endpoints.dart';
import '../navigation/app_navigation.dart';
import '../network/api_client.dart';
import 'firebase_service.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (_) {}
}

class NotificationService {
  static const MethodChannel _nativeNotifChannel =
      MethodChannel('com.geenei.serviceprovider/notifications');

  static const String _prefBroadcastSubscribed = 'fcm_broadcast_topics_v1';
  static const String _prefStatusTopic = 'fcm_status_topic';
  static const String _prefDistrictTopic = 'fcm_district_topic';

  static String? fcmToken;
  static bool _coreInitialized = false;
  static bool _messagingInitialized = false;
  static bool _backgroundHandlerRegistered = false;

  /// Safe early initialization before runApp() (no Activity-dependent permission prompt yet).
  static Future<void> initializeCore() async {
    await AppFirebaseService.initializeCore();
    if (_coreInitialized) return;
    try {
      if (!kIsWeb && !_backgroundHandlerRegistered) {
        FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
        _backgroundHandlerRegistered = true;
      }
      _coreInitialized = true;
    } catch (e) {
      debugPrint('[NotificationService] Core initialization error: $e');
    }
  }

  /// Initialize permission prompt, token fetch, broadcast topics, and notification listeners.
  static Future<void> initialize() async {
    if (_messagingInitialized) return;

    try {
      await initializeCore();
      final messaging = FirebaseMessaging.instance;

      // Isolate permission prompt so denied/exception never blocks token registration or listeners.
      try {
        final settings = await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
          provisional: false,
        );
        unawaited(
          AppFirebaseService.logEvent('notification_permission_status', parameters: {
            'status': settings.authorizationStatus.name,
          }),
        );
      } catch (e) {
        debugPrint('[NotificationService] Permission request error: $e');
      }

      // Sequentially request Location permission for live GPS tracking
      if (!kIsWeb) {
        try {
          var locPerm = await Geolocator.checkPermission();
          if (locPerm == LocationPermission.denied) {
            locPerm = await Geolocator.requestPermission();
          }
          unawaited(
            AppFirebaseService.logEvent('location_permission_status', parameters: {
              'status': locPerm.name,
            }),
          );
        } catch (e) {
          debugPrint('[NotificationService] Location permission error: $e');
        }
      }

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      await _refreshFcmToken();
      unawaited(ensureTokenSynced());

      // Subscribe all Android devices to broadcast topics for ALL-user campaigns.
      unawaited(ensureBroadcastTopicsSubscribed());

      // Sync segmented topics if a provider is already cached locally.
      unawaited(_syncCachedProviderTopics());

      // Listen for token refresh.
      messaging.onTokenRefresh.listen((newToken) async {
        if (newToken.isNotEmpty) {
          fcmToken = newToken;
          await syncTokenToBackend(newToken);
        }
      });

      // Handle Foreground Messages — show in Android system notification tray too.
      FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
        final title = message.notification?.title ??
            message.data['title']?.toString() ??
            'Geenei - सेवा साथी';
        final body = message.notification?.body ??
            message.data['body']?.toString() ??
            '';
        final type = message.data['type']?.toString() ?? 'general';
        debugPrint('[NotificationService] Foreground notification: $title - $body');

        unawaited(
          AppFirebaseService.logEvent('push_notification_received', parameters: {
            'type': type,
            'foreground': 1,
          }),
        );

        if (!kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android &&
            (title.isNotEmpty || body.isNotEmpty)) {
          try {
            await _nativeNotifChannel.invokeMethod('showNotification', {
              'title': title,
              'body': body,
            });
          } catch (e, stack) {
            debugPrint('[NotificationService] Native tray notification failed: $e');
            unawaited(
              AppFirebaseService.recordNonFatalError(
                e,
                stack,
                reason: 'native_tray_notification_failed',
              ),
            );
          }
        }
      });

      // Handle message click when app opens from background notification.
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _handleNotificationTap(message, fromTerminated: false);
      });

      // Handle message click when app was launched from terminated state via notification.
      if (!kIsWeb) {
        final initialMsg = await messaging.getInitialMessage();
        if (initialMsg != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _handleNotificationTap(initialMsg, fromTerminated: true);
          });
        }
      }

      _messagingInitialized = true;
    } catch (e, stack) {
      debugPrint('[NotificationService] Initialization error: $e');
      unawaited(
        AppFirebaseService.recordNonFatalError(
          e,
          stack,
          reason: 'notification_init_failed',
        ),
      );
    }
  }

  static void _handleNotificationTap(
    RemoteMessage message, {
    required bool fromTerminated,
  }) {
    final type = message.data['type']?.toString() ?? 'general';
    unawaited(
      AppFirebaseService.logEvent('push_notification_opened', parameters: {
        'type': type,
        'from_terminated': fromTerminated ? 1 : 0,
      }),
    );

    final nav = AppNavigation.navigatorKey.currentState;
    if (nav != null) {
      nav.push(
        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
      );
    }
  }

  /// Subscribes every device to global topics (`all_users` & `all_partners`) once.
  static Future<void> ensureBroadcastTopicsSubscribed() async {
    if (kIsWeb) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_prefBroadcastSubscribed) == true) return;

      final messaging = FirebaseMessaging.instance;
      await messaging.subscribeToTopic('all_users');
      await messaging.subscribeToTopic('all_partners');
      await prefs.setBool(_prefBroadcastSubscribed, true);
      debugPrint('[NotificationService] Subscribed to broadcast topics: all_users, all_partners');
    } catch (e) {
      debugPrint('[NotificationService] Broadcast topic subscribe skipped: $e');
    }
  }

  static Future<void> _syncCachedProviderTopics() async {
    final provider = await ApiClient.getProvider();
    if (provider != null) {
      await syncUserTopicSubscriptions(provider);
    }
  }

  /// Subscribes partner to status and district topics for targeted notifications.
  static Future<void> syncUserTopicSubscriptions(
    Map<String, dynamic>? provider,
  ) async {
    if (kIsWeb || provider == null || provider.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final messaging = FirebaseMessaging.instance;

      final rawStatus =
          (provider['verification_status'] ?? 'pending_verification')
              .toString()
              .trim()
              .toLowerCase()
              .replaceAll(RegExp(r'[^a-z0-9_]'), '_');
      final nextStatusTopic = 'status_$rawStatus';
      final prevStatusTopic = prefs.getString(_prefStatusTopic);
      if (prevStatusTopic != null &&
          prevStatusTopic.isNotEmpty &&
          prevStatusTopic != nextStatusTopic) {
        await messaging.unsubscribeFromTopic(prevStatusTopic);
      }
      if (prevStatusTopic != nextStatusTopic) {
        await messaging.subscribeToTopic(nextStatusTopic);
        await prefs.setString(_prefStatusTopic, nextStatusTopic);
      }

      final districtId = (provider['district_id'] ?? '').toString().trim();
      final nextDistrictTopic =
          districtId.isNotEmpty ? 'district_${districtId.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '')}' : '';
      final prevDistrictTopic = prefs.getString(_prefDistrictTopic);
      if (prevDistrictTopic != null &&
          prevDistrictTopic.isNotEmpty &&
          prevDistrictTopic != nextDistrictTopic) {
        await messaging.unsubscribeFromTopic(prevDistrictTopic);
      }
      if (nextDistrictTopic.isNotEmpty && prevDistrictTopic != nextDistrictTopic) {
        await messaging.subscribeToTopic(nextDistrictTopic);
        await prefs.setString(_prefDistrictTopic, nextDistrictTopic);
      }
    } catch (e) {
      debugPrint('[NotificationService] Segment topic sync skipped: $e');
    }
  }

  /// Remove user-specific segment topics on logout while keeping `all_users`.
  static Future<void> clearUserTopicSubscriptions() async {
    if (kIsWeb) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final messaging = FirebaseMessaging.instance;

      final statusTopic = prefs.getString(_prefStatusTopic);
      if (statusTopic != null && statusTopic.isNotEmpty) {
        await messaging.unsubscribeFromTopic(statusTopic);
        await prefs.remove(_prefStatusTopic);
      }

      final districtTopic = prefs.getString(_prefDistrictTopic);
      if (districtTopic != null && districtTopic.isNotEmpty) {
        await messaging.unsubscribeFromTopic(districtTopic);
        await prefs.remove(_prefDistrictTopic);
      }
    } catch (e) {
      debugPrint('[NotificationService] Clear segment topics skipped: $e');
    }
  }

  static Future<String?> _refreshFcmToken() async {
    try {
      await initializeCore();
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        fcmToken = token;
        debugPrint('[NotificationService] FCM Token: $fcmToken');
      }
      return fcmToken;
    } catch (e) {
      debugPrint('[NotificationService] Failed to get FCM token: $e');
      return fcmToken;
    }
  }

  /// Ensure device FCM token is fetched and synced to backend for logged-in user.
  static Future<void> ensureTokenSynced() async {
    final token = (fcmToken != null && fcmToken!.isNotEmpty)
        ? fcmToken!
        : await _refreshFcmToken();
    if (token != null && token.isNotEmpty) {
      await syncTokenToBackend(token);
    }
  }

  static Future<void> syncTokenToBackend(String token) async {
    try {
      final authToken = await ApiClient.getToken();
      if (authToken != null && authToken.isNotEmpty && token.isNotEmpty) {
        await ApiClient.dio.post(
          '',
          queryParameters: {'action': ApiEndpoints.updateFcmToken},
          data: {'fcm_token': token},
          options: Options(
            headers: {'Authorization': 'Bearer $authToken'},
          ),
        );
      }
    } catch (e) {
      debugPrint('[NotificationService] Failed to sync FCM token to backend: $e');
    }
  }
}
