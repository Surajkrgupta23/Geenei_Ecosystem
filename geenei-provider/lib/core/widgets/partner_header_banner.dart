import 'package:flutter/material.dart';
import '../constants/colors.dart';
import '../config/app_config.dart';
import 'user_avatar.dart';
import 'app_logo.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';

/// Reusable Partner Header Banner Component
/// Ensures identical design across Dashboard, Pending Verification, and other partner screens.
/// Features:
/// - Curved orange gradient banner container
/// - White circular container enclosing dynamic AppLogo on the left
/// - Dynamic App Name & Contextual Subtitle in center
/// - Double-ringed circular UserAvatar on the right, clickable to navigate to ProfileScreen
class PartnerHeaderBanner extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final Map<String, dynamic>? provider;
  final String? photo;
  final String? initial;
  final Widget? leading;
  final Widget? trailing;
  final bool showAvatar;
  final bool showNotificationBell;
  final int unreadCount;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onProfileTap;

  const PartnerHeaderBanner({
    super.key,
    this.title,
    this.subtitle,
    this.provider,
    this.photo,
    this.initial,
    this.leading,
    this.trailing,
    this.showAvatar = true,
    this.showNotificationBell = true,
    this.unreadCount = 0,
    this.onNotificationTap,
    this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    // Resolve provider photo
    final resolvedPhoto = (photo != null && photo!.trim().isNotEmpty)
        ? photo!.trim()
        : (provider?['profile_photo'] as String?)?.trim();

    // Resolve provider initial
    String resolvedInitial = 'P';
    if (initial != null && initial!.trim().isNotEmpty) {
      resolvedInitial = initial!.trim()[0].toUpperCase();
    } else if (provider?['name'] != null) {
      final nameStr = provider!['name'].toString().trim();
      if (nameStr.isNotEmpty) {
        resolvedInitial = nameStr[0].toUpperCase();
      }
    }

    final displayTitle = (title != null && title!.trim().isNotEmpty)
        ? title!.trim()
        : AppConfig.appName;

    final displaySubtitle = (subtitle != null && subtitle!.trim().isNotEmpty)
        ? subtitle!.trim()
        : 'Partner Portal | सेवा साथी';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x35FF6A00),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 4),
          ],

          // App Logo in Circular White Container
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x18000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: const ClipOval(
              child: Padding(
                padding: EdgeInsets.all(2),
                child: AppLogo(
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Title & Subtitle
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  displayTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16.5,
                    letterSpacing: -0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  displaySubtitle,
                  style: const TextStyle(
                    color: Color(0xFFFFE4D6),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Notification Bell & Provider Circle Avatar
          if (trailing != null)
            trailing!
          else ...[
            if (showNotificationBell) ...[
              Tooltip(
                message: 'सूचनाएं (Notifications)',
                child: InkWell(
                  onTap: onNotificationTap ??
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => NotificationsScreen(provider: provider),
                          ),
                        );
                      },
                  borderRadius: BorderRadius.circular(20),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.2),
                        ),
                        child: const Icon(
                          Icons.notifications_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      if (unreadCount > 0)
                        Positioned(
                          top: -4,
                          right: -4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.white, width: 1.5),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x33000000),
                                  blurRadius: 4,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                unreadCount > 99 ? '99+' : '$unreadCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (showAvatar) const SizedBox(width: 8),
            ],
            if (showAvatar)
              Tooltip(
                message: 'प्रोफ़ाइल (Profile)',
                child: InkWell(
                  onTap: onProfileTap ??
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProfileScreen(provider: provider),
                          ),
                        );
                      },
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x28000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: UserAvatar(
                      photo: resolvedPhoto,
                      initial: resolvedInitial,
                      size: 38,
                      borderWidth: 1.5,
                      borderColor: AppColors.brandOrange,
                      hasShadow: false,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
