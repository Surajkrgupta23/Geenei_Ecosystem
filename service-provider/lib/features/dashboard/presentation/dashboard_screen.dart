import 'package:flutter/material.dart';
import '../../jobs/presentation/provider_jobs_screen.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import '../../../core/constants/colors.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/firebase_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/partner_header_banner.dart';
import '../../../core/widgets/remote_announcement_banner.dart';
import '../../auth/presentation/login_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../verification/presentation/pending_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic>? _dashData;
  Map<String, dynamic>? _cachedProvider;
  bool _isLoading = true;
  DateTime? _lastBackPressAt;

  Widget _buildDashboardNavTab({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    const activeColor = Color(0xFFFF5E00);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFFFFF0E6) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isActive ? activeColor : const Color(0xFF64748B), size: 22),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? activeColor : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleBackPressed() {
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
    AppFirebaseService.logEvent('dashboard_viewed');
    AppFirebaseService.triggerInAppEvent('dashboard_opened');
    NotificationService.initialize().then((_) => NotificationService.ensureTokenSynced());
    _loadInitialProvider();
    _fetchDashboard();
  }

  Future<void> _loadInitialProvider() async {
    final cached = await ApiClient.getProvider();
    if (cached != null && mounted) {
      setState(() {
        _cachedProvider = cached;
      });
    }
  }

  Future<void> _fetchDashboard() async {
    try {
      final token = await ApiClient.getToken();
      final response = await ApiClient.dio.get(
        '',
        queryParameters: {'action': ApiEndpoints.dashboard},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      if (!mounted) return;
      final resData = response.data;
      final msg = resData?['message']?.toString() ?? '';

      if (msg.contains('pending_verification') || resData?['data']?['status'] == 'pending_verification') {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => PendingScreen(initialProviderData: _cachedProvider)),
          (route) => false,
        );
        return;
      }

      setState(() {
        _isLoading = false;
        if (resData != null && resData['success'] == true) {
          _dashData = resData['data'];
          if (_dashData?['provider'] is Map<String, dynamic>) {
            _cachedProvider = _dashData!['provider'];
            ApiClient.saveProvider(_dashData!['provider']);
          }
        }
      });

      if (resData == null || resData['success'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg.isNotEmpty ? msg : 'Unable to load dashboard')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rawName = (_dashData?['provider']?['name'] as String?)?.trim() ??
        (_cachedProvider?['name'] as String?)?.trim() ??
        '';
    final displayName = rawName.isNotEmpty ? rawName : 'Partner';
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'P';
    final photo = (_dashData?['provider']?['profile_photo'] as String?)?.trim() ??
        (_cachedProvider?['profile_photo'] as String?)?.trim();
    final category = (_dashData?['provider']?['category'] as String?) ??
        (_cachedProvider?['category'] as String?) ??
        'Service Partner';
    final city = (_dashData?['provider']?['city'] as String?) ??
        (_cachedProvider?['city'] as String?) ??
        '';
    final dynamic rawRadius = _dashData?['provider']?['service_radius'] ??
        _dashData?['provider']?['radius'] ??
        _cachedProvider?['service_radius'] ??
        _cachedProvider?['radius'];
    final String radiusText = (rawRadius != null && rawRadius.toString().trim().isNotEmpty)
        ? '${rawRadius} km'
        : '15 km';

    final providerForProfile = _dashData?['provider'] ?? _cachedProvider;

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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: _buildDashboardNavTab(
                    icon: Icons.home_rounded,
                    label: 'होम (Home)',
                    isActive: true,
                    onTap: () {},
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildDashboardNavTab(
                    icon: Icons.work_outline_rounded,
                    label: 'जॉब्स (Jobs)',
                    isActive: false,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ProviderJobsScreen()),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildDashboardNavTab(
                    icon: Icons.person_outline_rounded,
                    label: 'प्रोफ़ाइल (Profile)',
                    isActive: false,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ProfileScreen()),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: Container(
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
                child: _isLoading && _cachedProvider == null
                    ? const Center(child: CircularProgressIndicator(color: AppColors.brandOrange))
                    : SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Reusable Brand Header Banner
                                PartnerHeaderBanner(
                                  subtitle: 'Partner Dashboard | सेवा साथी',
                                  provider: providerForProfile,
                                  photo: photo,
                                  initial: initial,
                                ),
                                const SizedBox(height: 16),
                                const RemoteAnnouncementBanner(),

                                // Greeting Banner with Partner Name
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(22),
                                  decoration: BoxDecoration(
                                    gradient: AppColors.brandGradient,
                                    borderRadius: BorderRadius.circular(22),
                                    boxShadow: const [
                                      BoxShadow(color: Color(0x40FF6A00), blurRadius: 20, offset: Offset(0, 8)),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'नमस्ते! आपका स्वागत है 🙏',
                                        style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: Colors.white),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'पार्टनर डैशबोर्ड • Certified Partner | सेवा साथी',
                                        style: TextStyle(fontSize: 12.5, color: Color(0xFFFFEDD5), fontWeight: FontWeight.w600),
                                      ),
                                      const SizedBox(height: 14),

                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.18),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: Colors.white.withOpacity(0.35)),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                _dashData?['welcome_message'] ?? 'Thank you for joining ${AppConfig.appName}, we will serve soon',
                                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12.5),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Partner Identity Card
                                Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
                                    boxShadow: const [
                                      BoxShadow(color: Color(0x10FF7A00), blurRadius: 18, offset: Offset(0, 6)),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      UserAvatar(
                                        photo: photo,
                                        initial: initial,
                                        size: 54,
                                        borderWidth: 2.2,
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              displayName,
                                              style: const TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.w900,
                                                color: AppColors.textHeading,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              category,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.brandOrangeDark,
                                              ),
                                            ),
                                            if (city.isNotEmpty) ...[
                                              const SizedBox(height: 3),
                                              Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  const Padding(
                                                    padding: EdgeInsets.only(top: 1),
                                                    child: Icon(Icons.location_on_rounded, size: 13, color: AppColors.brandOrange),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Expanded(
                                                    child: Text(
                                                      city,
                                                      style: const TextStyle(
                                                        color: AppColors.textMuted,
                                                        fontSize: 11.5,
                                                        fontWeight: FontWeight.w500,
                                                        height: 1.25,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                            const SizedBox(height: 5),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFEFF6FF),
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: const Color(0xFFBFDBFE), width: 0.8),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(Icons.radar_rounded, size: 12, color: Color(0xFF2563EB)),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    'कार्य दायरा (Range): $radiusText',
                                                    style: const TextStyle(
                                                      color: Color(0xFF1D4ED8),
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w800,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFECFDF5),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: const Color(0xFFA7F3D0)),
                                        ),
                                        child: const Text(
                                          'Active Partner',
                                          style: TextStyle(
                                            color: Color(0xFF047857),
                                            fontWeight: FontWeight.w800,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Metric Stat Cards
                                Row(
                                  children: [
                                    _buildStatCard(
                                      'Today\'s Earnings',
                                      _dashData?['metrics']?['today_earnings']?.toString() ?? '₹0.00',
                                      Icons.account_balance_wallet_rounded,
                                      const Color(0xFF059669),
                                    ),
                                    const SizedBox(width: 10),
                                    _buildStatCard(
                                      'Completed Jobs',
                                      _dashData?['metrics']?['completed_jobs']?.toString() ?? '0',
                                      Icons.task_alt_rounded,
                                      const Color(0xFF2563EB),
                                    ),
                                    const SizedBox(width: 10),
                                    _buildStatCard(
                                      'Rating',
                                      '${_dashData?['metrics']?['rating'] ?? '5.0'} ★',
                                      Icons.star_rounded,
                                      const Color(0xFFEA580C),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),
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

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
          boxShadow: const [
            BoxShadow(color: Color(0x08000000), blurRadius: 8, offset: Offset(0, 3)),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textHeading)),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted, fontWeight: FontWeight.bold),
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
