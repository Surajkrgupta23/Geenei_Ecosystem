import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../services/firebase_service.dart';
import '../services/notification_service.dart';
import 'dio_firebase_interceptor.dart';

class ApiClient {
  static Dio? _dio;

  static Dio get dio {
    if (_dio != null) return _dio!;
    final instance = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        validateStatus: (status) => true,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );
    instance.interceptors.add(DioFirebaseInterceptor());
    _dio = instance;
    return instance;
  }

  /// Sync base URL if Remote Config overrides API endpoint dynamically.
  static void syncBaseUrl() {
    if (_dio != null) {
      final targetUrl = AppConfig.baseUrl;
      if (_dio!.options.baseUrl != targetUrl) {
        _dio!.options.baseUrl = targetUrl;
      }
    }
  }

  static const String _keyToken = 'auth_token';
  static const String _keyProvider = 'provider_data';

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyToken);
  }

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, token);
  }

  static Future<Map<String, dynamic>?> getProvider() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_keyProvider);
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }

  static Future<void> saveProvider(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyProvider, jsonEncode(data));
    unawaited(AppFirebaseService.syncUserContext(data));
    unawaited(NotificationService.syncUserTopicSubscriptions(data));
  }

  static Future<void> clearAuth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyProvider);
    unawaited(AppFirebaseService.clearUserContext());
    unawaited(NotificationService.clearUserTopicSubscriptions());
  }
}
