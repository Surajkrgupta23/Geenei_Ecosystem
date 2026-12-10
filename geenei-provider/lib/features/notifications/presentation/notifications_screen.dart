import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../../core/constants/colors.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/firebase_service.dart';
import '../../../core/widgets/partner_header_banner.dart';

class NotificationsScreen extends StatefulWidget {
  final Map<String, dynamic>? provider;

  const NotificationsScreen({super.key, this.provider});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _isLoading = true;
  List<dynamic> _notifications = [];
  int _unreadCount = 0;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    AppFirebaseService.logEvent('notifications_opened');
    _fetchNotifications();
  }

  Future<void> _fetchNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final token = await ApiClient.getToken();
      final response = await ApiClient.dio.get(
        '',
        queryParameters: {'action': ApiEndpoints.notifications},
        options: Options(
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );

      final data = response.data is Map ? response.data : null;
      if (data != null && data['success'] == true) {
        final payload = data['data'] as Map<String, dynamic>?;
        setState(() {
          _notifications = payload?['notifications'] as List<dynamic>? ?? [];
          _unreadCount = (payload?['unread_count'] as num?)?.toInt() ?? 0;
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = data?['message']?.toString() ?? 'सूचनाएं लोड करने में त्रुटि';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'सर्वर से कनेक्ट करने में विफल: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _markAsRead(int? id) async {
    AppFirebaseService.logEvent('notification_marked_read', parameters: {
      'mark_all': id == null ? 1 : 0,
    });
    try {
      final token = await ApiClient.getToken();
      await ApiClient.dio.post(
        '',
        queryParameters: {'action': ApiEndpoints.markNotificationRead},
        data: id != null ? {'id': id} : {},
        options: Options(
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );

      setState(() {
        if (id == null) {
          for (var n in _notifications) {
            if (n is Map) n['is_read'] = true;
          }
          _unreadCount = 0;
        } else {
          for (var n in _notifications) {
            if (n is Map && n['id'] == id) {
              if (n['is_read'] == false) {
                n['is_read'] = true;
                _unreadCount = (_unreadCount > 0) ? _unreadCount - 1 : 0;
              }
            }
          }
        }
      });
    } catch (_) {}
  }

  Widget _getIconForType(String? type) {
    IconData iconData = Icons.notifications_active_rounded;
    Color iconColor = AppColors.brandOrange;

    if (type == 'registration_submitted') {
      iconData = Icons.celebration_rounded;
      iconColor = const Color(0xFF10B981);
    } else if (type == 'status_update') {
      iconData = Icons.verified_user_rounded;
      iconColor = const Color(0xFF3B82F6);
    } else if (type == 'rejection') {
      iconData = Icons.error_outline_rounded;
      iconColor = const Color(0xFFEF4444);
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(iconData, color: iconColor, size: 22),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Column(
          children: [
            // Standard Header Banner
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: PartnerHeaderBanner(
                title: AppConfig.appName,
                subtitle: 'सूचना केंद्र | Notifications',
                provider: widget.provider,
                showAvatar: false,
                showNotificationBell: false,
                leading: IconButton(
                  onPressed: () {
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
                  tooltip: 'वापस जाएं',
                ),
              ),
            ),

            // Top action bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                children: [
                  const Text(
                    'सभी सूचनाएं',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textHeading,
                    ),
                  ),
                  if (_unreadCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.brandOrange,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$_unreadCount नई',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (_notifications.isNotEmpty && _unreadCount > 0)
                    TextButton(
                      onPressed: () => _markAsRead(null),
                      child: const Text(
                        'सब पढ़ा हुआ मार्क करें',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.brandOrange,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Content List
            Expanded(
              child: RefreshIndicator(
                onRefresh: _fetchNotifications,
                color: AppColors.brandOrange,
                child: _buildBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brandOrange),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 48, color: Color(0xFF94A3B8)),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 14),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _fetchNotifications,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandOrange,
                  foregroundColor: Colors.white,
                ),
                child: const Text('पुनः प्रयास करें'),
              ),
            ],
          ),
        ),
      );
    }

    if (_notifications.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(Icons.notifications_none_rounded, size: 52, color: Color(0xFF94A3B8)),
            ),
            const SizedBox(height: 16),
            const Text(
              'कोई नई सूचना नहीं है',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textHeading,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'आपके आवेदन और ऑर्डर्स के सभी अपडेट्स यहाँ दिखाई देंगे।',
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: _notifications.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = _notifications[index] as Map<String, dynamic>;
        final id = (item['id'] as num?)?.toInt();
        final title = item['title']?.toString() ?? 'सूचना';
        final body = item['body']?.toString() ?? '';
        final type = item['type']?.toString() ?? 'general';
        final isRead = item['is_read'] == true;
        final createdAt = item['created_at']?.toString() ?? '';

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              if (!isRead && id != null) {
                _markAsRead(id);
              }
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isRead ? Colors.white : const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isRead ? const Color(0xFFE2E8F0) : const Color(0xFFFED7AA),
                  width: isRead ? 1 : 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isRead ? 0.02 : 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _getIconForType(type),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: isRead ? FontWeight.w600 : FontWeight.w700,
                                  color: AppColors.textHeading,
                                ),
                              ),
                            ),
                            if (!isRead)
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(top: 4, left: 6),
                                decoration: const BoxDecoration(
                                  color: AppColors.brandOrange,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          body,
                          style: TextStyle(
                            fontSize: 13,
                            color: isRead ? const Color(0xFF475569) : const Color(0xFF1E293B),
                            height: 1.35,
                          ),
                        ),
                        if (createdAt.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            createdAt,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
