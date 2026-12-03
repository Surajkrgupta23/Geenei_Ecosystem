import 'package:flutter/material.dart';
import '../config/app_config.dart';

class AppLogo extends StatelessWidget {
  final double? width;
  final double? height;
  final BoxFit fit;

  const AppLogo({
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
  });

  @override
  Widget build(BuildContext context) {
    final url = AppConfig.appLogoUrl.trim();
    if (url.startsWith('http://') || url.startsWith('https://')) {
      final normalized = AppConfig.normalizeAssetUrl(url);
      return Image.network(
        normalized,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => Image.asset(
          'assets/images/app_logo.webp',
          width: width,
          height: height,
          fit: fit,
        ),
      );
    }
    return Image.asset(
      url.isNotEmpty ? url : 'assets/images/app_logo.webp',
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => Image.asset(
        'assets/images/app_logo.webp',
        width: width,
        height: height,
        fit: fit,
      ),
    );
  }
}
