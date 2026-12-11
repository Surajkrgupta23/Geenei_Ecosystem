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
    final url = AppConfig.normalizeAssetUrl(AppConfig.appLogoUrl.trim());
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return SizedBox(width: width, height: height);
    }
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => SizedBox(width: width, height: height),
    );
  }
}
