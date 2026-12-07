import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class AppConfig {
  static const String _backendRoot = 'https://risingayodhya.com/cp_backend';
  static const String baseUrl = '$_backendRoot/services_backend/api/index.php';
  static const String imageBaseUrl = '$_backendRoot/';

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
