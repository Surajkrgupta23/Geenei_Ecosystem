import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../constants/colors.dart';

class UserAvatar extends StatelessWidget {
  final String? photo;
  final Uint8List? imageBytes;
  final String initial;
  final double size;
  final double borderWidth;
  final Color borderColor;
  final bool hasShadow;

  const UserAvatar({
    super.key,
    required this.photo,
    this.imageBytes,
    required this.initial,
    this.size = 72,
    this.borderWidth = 2.5,
    this.borderColor = AppColors.brandOrange,
    this.hasShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    ImageProvider? imageProvider;

    if (imageBytes != null && imageBytes!.isNotEmpty) {
      imageProvider = MemoryImage(imageBytes!);
    } else if (photo != null && photo!.trim().isNotEmpty) {
      final trimmed = photo!.trim();
      if (trimmed.startsWith('data:image/')) {
        try {
          final commaIdx = trimmed.indexOf(',');
          if (commaIdx != -1) {
            final bytes = base64Decode(trimmed.substring(commaIdx + 1));
            imageProvider = MemoryImage(bytes);
          }
        } catch (_) {}
      } else if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        imageProvider = NetworkImage(trimmed);
      } else {
        String base = AppConfig.baseUrl;
        if (base.contains('/api/index.php')) {
          base = base.replaceAll('/api/index.php', '');
        } else if (base.contains('/index.php')) {
          base = base.replaceAll('/index.php', '');
        }
        if (base.endsWith('/')) {
          base = base.substring(0, base.length - 1);
        }
        final cleanPath = trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
        imageProvider = NetworkImage('$base/$cleanPath');
      }
    }

    final fallbackWidget = Center(
      child: Text(
        initial.isNotEmpty ? initial[0].toUpperCase() : 'P',
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w900,
          color: AppColors.brandOrangeDark,
        ),
      ),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFFFF7ED),
        border: borderWidth > 0 ? Border.all(color: borderColor, width: borderWidth) : null,
        boxShadow: hasShadow
            ? [
                BoxShadow(
                  color: borderColor.withOpacity(0.18),
                  blurRadius: size * 0.14,
                  offset: Offset(0, size * 0.05),
                ),
              ]
            : null,
      ),
      child: ClipOval(
        child: imageProvider != null
            ? Image(
                image: imageProvider,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => fallbackWidget,
              )
            : fallbackWidget,
      ),
    );
  }
}
