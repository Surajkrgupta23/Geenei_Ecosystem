import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import '../../../core/constants/colors.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/firebase_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../core/widgets/partner_header_banner.dart';
import '../../../core/widgets/remote_announcement_banner.dart';
import '../../auth/presentation/login_screen.dart';
import '../../dashboard/presentation/dashboard_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../notifications/presentation/notifications_screen.dart';

class PendingScreen extends StatefulWidget {
  final String? phone;
  final Map<String, dynamic>? initialProviderData;
  const PendingScreen({super.key, this.phone, this.initialProviderData});

  @override
  State<PendingScreen> createState() => _PendingScreenState();
}

class _PendingScreenState extends State<PendingScreen> {
  bool _isChecking = false;
  int _unreadCount = 0;
  int _currentTabIndex = 0;
  Map<String, dynamic>? _providerData;
  DateTime? _lastBackPressAt;

  void _switchTab(int index) {
    if (_currentTabIndex == index) return;
    setState(() => _currentTabIndex = index);
  }

  void _handleBackPressed() {
    if (_currentTabIndex != 0) {
      _switchTab(0);
      return;
    }

    final now = DateTime.now();
    if (_lastBackPressAt == null ||
        now.difference(_lastBackPressAt!) > const Duration(seconds: 2)) {
      _lastBackPressAt = now;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('ऐप बंद करने के लिए दोबारा Back दबाएँ'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    SystemNavigator.pop();
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialProviderData != null) {
      _providerData = widget.initialProviderData;
    }
    AppFirebaseService.logEvent('verification_status_viewed', parameters: {
      'status': (_providerData?['verification_status'] ?? 'pending_verification').toString(),
    });
    AppFirebaseService.triggerInAppEvent('verification_pending_viewed');
    _initData();
  }

  Future<void> _initData() async {
    // 1. Try local cache first for instant display
    final cached = await ApiClient.getProvider();
    if (cached != null && mounted) {
      setState(() {
        _providerData ??= cached;
      });
    }
    // 2. Fetch fresh from backend & ensure FCM token synced
    NotificationService.initialize().then((_) => NotificationService.ensureTokenSynced());
    await Future.wait([
      _fetchProviderInfo(),
      _fetchUnreadCount(),
    ]);
  }

  Future<void> _fetchUnreadCount() async {
    try {
      final token = await ApiClient.getToken();
      if (token == null || token.isEmpty) return;
      final res = await ApiClient.dio.get(
        '',
        queryParameters: {'action': ApiEndpoints.notifications},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      if (res.data != null && res.data['success'] == true) {
        final payload = res.data['data'] as Map<String, dynamic>?;
        setState(() {
          _unreadCount = (payload?['unread_count'] as num?)?.toInt() ?? 0;
        });
      }
    } catch (_) {}
  }

  Future<void> _fetchProviderInfo() async {
    try {
      final token = await ApiClient.getToken();
      final response = await ApiClient.dio.get(
        '',
        queryParameters: {'action': ApiEndpoints.status},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      if (response.data != null && response.data['success'] == true) {
        final data = response.data['data'];
        if (data is Map<String, dynamic>) {
          setState(() {
            _providerData = data;
          });
          await ApiClient.saveProvider(data);
        }
      }
    } catch (_) {}
  }

  Future<void> _checkStatus() async {
    setState(() => _isChecking = true);
    try {
      final token = await ApiClient.getToken();
      final response = await ApiClient.dio.get(
        '',
        queryParameters: {'action': ApiEndpoints.status},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      if (!mounted) return;
      setState(() => _isChecking = false);

      final data = response.data;
      if (data != null && data['success'] == true) {
        final providerMap = data['data'];
        if (providerMap is Map<String, dynamic>) {
          setState(() {
            _providerData = providerMap;
          });
          await ApiClient.saveProvider(providerMap);
        }

        final status = data['data']?['verification_status'];
        AppFirebaseService.logEvent('verification_refreshed', parameters: {
          'status': (status ?? 'pending_verification').toString(),
        });
        if (status == 'verified') {
          AppFirebaseService.logEvent('verification_status_changed', parameters: {
            'new_status': 'verified',
          });
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const DashboardScreen()),
            (route) => false,
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Status: Under Review (सत्यापन प्रक्रियाधीन)'),
              backgroundColor: AppColors.brandOrangeDark,
            ),
          );
        }
      } else {
        final msg = data?['message'] ?? 'Unable to check verification status';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg.toString())));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isChecking = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Network error. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rawName = (_providerData?['name'] as String?)?.trim() ?? '';
    final displayName = rawName.isNotEmpty ? rawName : (widget.phone != null ? 'Partner (${widget.phone})' : 'Service Partner');
    final initial = rawName.isNotEmpty ? rawName[0].toUpperCase() : 'P';
    final photo = (_providerData?['profile_photo'] as String?)?.trim();
    final category = (_providerData?['category'] as String?) ?? 'Service Partner';
    final city = (_providerData?['city'] as String?) ?? (_providerData?['district_name'] as String?) ?? '';
    final pacs = (_providerData?['pacs_name'] as String?) ?? '';
    final district = (_providerData?['district_name'] ?? _providerData?['district'] ?? '').toString().trim();
    final tehsil = (_providerData?['tehsil_name'] ?? _providerData?['tehsil'] ?? '').toString().trim();
    final block = (_providerData?['block_name'] ?? _providerData?['block'] ?? '').toString().trim();
    final samitiParts = <String>[
      if (district.isNotEmpty) 'जिला: $district',
      if (tehsil.isNotEmpty) 'तहसील: $tehsil',
      if (block.isNotEmpty) 'ब्लॉक: $block',
    ];
    final samitiLocation = samitiParts.isNotEmpty ? ' — ${samitiParts.join(', ')}' : '';
    final status = (_providerData?['verification_status'] as String?) ?? 'pending_verification';
    final rejectionReason = (_providerData?['rejection_reason'] as String?)?.trim();

    String pillText = 'Level 1: लंबित';
    Color pillBg = const Color(0xFFFEF3C7);
    Color pillTextColor = const Color(0xFFB45309);
    Color pillBorder = const Color(0xFFFDE68A);
    IconData statusIcon = Icons.pending_actions_rounded;
    String statusTitle = 'समिति सत्यापन लंबित';
    String statusDesc = pacs.isNotEmpty
        ? 'समिति ($pacs$samitiLocation) द्वारा दस्तावेज़ जांच प्रगति पर है।'
        : 'समिति स्तर पर दस्तावेज़ जांच प्रगति पर है।';

    if (status == 'under_review') {
      pillText = 'Level 2: साक्षात्कार';
      pillBg = const Color(0xFFEDE9FE);
      pillTextColor = const Color(0xFF6D28D9);
      pillBorder = const Color(0xFFDDD6FE);
      statusIcon = Icons.record_voice_over_rounded;
      statusTitle = 'एडमिन साक्षात्कार लंबित';
      statusDesc = 'मुख्य एडमिन स्तर पर साक्षात्कार एवं अंतिम समीक्षा प्रक्रियाधीन है।';
    } else if (status == 'rejected') {
      pillText = 'अस्वीकृत';
      pillBg = const Color(0xFFFEE2E2);
      pillTextColor = const Color(0xFFDC2626);
      pillBorder = const Color(0xFFFECACA);
      statusIcon = Icons.cancel_rounded;
      statusTitle = 'आवेदन अस्वीकृत';
      statusDesc = (rejectionReason != null && rejectionReason.isNotEmpty)
          ? 'कारण: $rejectionReason'
          : 'समीक्षा उपरांत आपका आवेदन स्वीकार नहीं किया जा सका।';
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackPressed();
      },
      child: Scaffold(
      backgroundColor: Colors.white,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0), width: 1)),
          boxShadow: [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 12,
              offset: Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: _buildNavTab(
                    index: 0,
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home_rounded,
                    label: 'होम (Home)',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildNavTab(
                    index: 1,
                    icon: Icons.person_outline_rounded,
                    activeIcon: Icons.person_rounded,
                    label: 'प्रोफ़ाइल (Profile)',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: _currentTabIndex == 1
          ? ProfileScreen(
              provider: _providerData,
              onBack: () => _switchTab(0),
              onProviderUpdated: (updated) {
                if (mounted) {
                  setState(() => _providerData = updated);
                }
              },
            )
          : Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/register_bg.webp'),
            fit: BoxFit.fill,
            alignment: Alignment.topCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Reusable Brand Header Banner matching all pages
                          PartnerHeaderBanner(
                            subtitle: 'Partner Portal | सेवा साथी',
                            provider: _providerData,
                            photo: photo,
                            initial: initial,
                            showAvatar: false,
                            unreadCount: _unreadCount,
                            onNotificationTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => NotificationsScreen(provider: _providerData),
                                ),
                              );
                              _fetchUnreadCount();
                            },
                          ),
                          const SizedBox(height: 16),
                          const RemoteAnnouncementBanner(),

                          // Partner Greeting & Verification Status Card
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
                              boxShadow: const [
                                BoxShadow(color: Color(0x10FF7A00), blurRadius: 20, offset: Offset(0, 6)),
                              ],
                            ),
                            child: Column(
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    UserAvatar(
                                      photo: photo,
                                      initial: initial,
                                      size: 50,
                                      borderWidth: 2,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment: CrossAxisAlignment.center,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  displayName,
                                                  style: const TextStyle(
                                                    fontSize: 16.5,
                                                    fontWeight: FontWeight.w900,
                                                    color: AppColors.textHeading,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            category,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.brandOrangeDark,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (city.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                const Icon(Icons.location_on_rounded, size: 12, color: AppColors.brandOrange),
                                                const SizedBox(width: 3),
                                                Expanded(
                                                  child: Text(
                                                    city,
                                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                const Divider(color: Color(0xFFFFEDD5), height: 1, thickness: 1),
                                const SizedBox(height: 14),

                                // 2-Step Progress Stepper
                                _buildTwoStepTracker(status),

                                // Compact & Sleek Status Info Bar
                                Container(
                                  margin: const EdgeInsets.only(top: 10),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                  decoration: BoxDecoration(
                                    color: pillBg.withValues(alpha: 0.5),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: pillBorder, width: 1),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: pillBg,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(statusIcon, color: pillTextColor, size: 18),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              statusTitle,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.textHeading,
                                              ),
                                            ),
                                            const SizedBox(height: 1),
                                            Text(
                                              statusDesc,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors.textSubheading,
                                                height: 1.3,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Action Buttons
                          Container(
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: AppColors.brandGradient,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: const [
                                BoxShadow(color: Color(0x35FF6A00), blurRadius: 14, offset: Offset(0, 4)),
                              ],
                            ),
                            child: ElevatedButton.icon(
                              onPressed: _isChecking ? null : _checkStatus,
                              icon: _isChecking
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                  : const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
                              label: const Text(
                                'Check Verification Status (स्टेटस जांचें)',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),

                          Center(
                            child: TextButton.icon(
                              onPressed: () async {
                                AppFirebaseService.logEvent('logout', parameters: {'source': 'pending_screen'});
                                await ApiClient.clearAuth();
                                if (!mounted) return;
                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                                  (route) => false,
                                );
                              },
                              icon: const Icon(Icons.logout_rounded, color: AppColors.textMuted, size: 16),
                              label: const Text('Logout (लॉगआउट)', style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold, fontSize: 13)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const _BottomWavesBar(),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildTwoStepTracker(String status) {
    final bool l1Done = (status == 'under_review' || status == 'verified');
    final bool l1Active = (status == 'pending_verification' || status == 'interview_scheduled' || status == 'pending');
    final bool l2Done = (status == 'verified');
    final bool l2Active = (status == 'under_review');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_outlined, size: 15, color: AppColors.brandOrangeDark),
              const SizedBox(width: 5),
              const Expanded(
                child: Text(
                  '2-चरणीय सत्यापन प्रक्रिया',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    color: AppColors.textHeading,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: l2Active
                      ? const Color(0xFFEDE9FE)
                      : (l1Done ? const Color(0xFFECFDF5) : const Color(0xFFFEF3C7)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  l2Active
                      ? 'Step 2: साक्षात्कार'
                      : (l1Done ? 'Step 1: पूर्ण' : 'Step 1: प्रगति पर'),
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: l2Active
                        ? const Color(0xFF6D28D9)
                        : (l1Done ? const Color(0xFF047857) : const Color(0xFFB45309)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              // Step 1: PACS Level
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
                  decoration: BoxDecoration(
                    color: l1Done
                        ? const Color(0xFFECFDF5)
                        : (l1Active ? Colors.white : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: l1Done
                          ? const Color(0xFFA7F3D0)
                          : (l1Active ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0)),
                      width: l1Active ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: l1Done
                              ? const Color(0xFF10B981)
                              : (l1Active ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1)),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: l1Done
                              ? const Icon(Icons.check, color: Colors.white, size: 14)
                              : const Text('1', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.white)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Step 1: समिति',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: AppColors.textHeading),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              l1Done ? 'सत्यापित ✅' : 'जांच लंबित ⏳',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: l1Done ? const Color(0xFF059669) : const Color(0xFFD97706),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Arrow
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 3),
                child: Icon(Icons.arrow_forward_rounded, size: 13, color: Color(0xFFCBD5E1)),
              ),

              // Step 2: Main Admin Level
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
                  decoration: BoxDecoration(
                    color: l2Done
                        ? const Color(0xFFECFDF5)
                        : (l2Active ? Colors.white : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: l2Done
                          ? const Color(0xFFA7F3D0)
                          : (l2Active ? const Color(0xFF8B5CF6) : const Color(0xFFE2E8F0)),
                      width: l2Active ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: l2Done
                              ? const Color(0xFF10B981)
                              : (l2Active ? const Color(0xFF8B5CF6) : const Color(0xFFCBD5E1)),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: l2Done
                              ? const Icon(Icons.check, color: Colors.white, size: 14)
                              : Text('2', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: l2Active ? Colors.white : const Color(0xFF64748B))),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Step 2: एडमिन',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: AppColors.textHeading),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              l2Done
                                  ? 'सत्यापित ✅'
                                  : (l2Active ? 'साक्षात्कार ⏳' : 'लंबित 🔒'),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: l2Done
                                    ? const Color(0xFF059669)
                                    : (l2Active ? const Color(0xFF7C3AED) : const Color(0xFF94A3B8)),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  Widget _buildNavTab({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final isActive = _currentTabIndex == index;
    return InkWell(
      onTap: () => _switchTab(index),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFFFFF7ED) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive ? const Color(0xFFFED7AA) : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isActive ? activeIcon : icon,
              size: 20,
              color: isActive ? AppColors.brandOrange : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                color: isActive ? AppColors.brandOrangeDark : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomWavesBar extends StatelessWidget {
  const _BottomWavesBar();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      width: double.infinity,
      child: CustomPaint(
        painter: _WavePainter(),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bluePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF1D4ED8), Color(0xFF3B82F6)],
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
      ).createShader(Rect.fromLTWH(0, 0, size.width * 0.55, size.height));

    final bluePath = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.2)
      ..quadraticBezierTo(size.width * 0.18, 0, size.width * 0.38, size.height * 0.55)
      ..quadraticBezierTo(size.width * 0.48, size.height * 0.9, size.width * 0.6, size.height)
      ..close();
    canvas.drawPath(bluePath, bluePaint);

    final orangePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFF7A00), Color(0xFFFF5200)],
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
      ).createShader(Rect.fromLTWH(size.width * 0.4, 0, size.width * 0.6, size.height));

    final orangePath = Path()
      ..moveTo(size.width, size.height)
      ..lineTo(size.width, size.height * 0.15)
      ..quadraticBezierTo(size.width * 0.8, 0, size.width * 0.55, size.height * 0.6)
      ..quadraticBezierTo(size.width * 0.45, size.height * 0.95, size.width * 0.38, size.height)
      ..close();
    canvas.drawPath(orangePath, orangePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
