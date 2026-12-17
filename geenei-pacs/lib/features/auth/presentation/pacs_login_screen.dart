import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/colors.dart';
import '../../../core/network/api_client.dart';
import '../../dashboard/presentation/pacs_dashboard_screen.dart';

class PacsLoginScreen extends StatefulWidget {
  const PacsLoginScreen({super.key});

  @override
  State<PacsLoginScreen> createState() => _PacsLoginScreenState();
}

class _PacsLoginScreenState extends State<PacsLoginScreen> {
  // Cascading Selection Lists
  List<dynamic> _districts = [];
  List<dynamic> _tehseels = [];
  List<dynamic> _blocks = [];
  List<dynamic> _societies = [];

  // Selected IDs
  String? _selectedDistrictId;
  String? _selectedTehseelId;
  String? _selectedBlockId;
  String? _selectedSocietyId;
  Map<String, dynamic>? _selectedSocietyData;

  // Loading flags
  bool _isLoadingDistricts = false;
  bool _isLoadingTehseels = false;
  bool _isLoadingBlocks = false;
  bool _isLoadingSocieties = false;
  bool _isLoggingIn = false;

  // Password controller initialized EMPTY (no prefill)
  final TextEditingController _passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _rememberMe = true;

  @override
  void initState() {
    super.initState();
    AppConfig.loadDynamicSettings().then((_) {
      if (mounted) setState(() {});
    });
    _loadDistricts();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  void _showToast(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
        backgroundColor: isError ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // 1. Load Districts from master_district
  Future<void> _loadDistricts() async {
    setState(() => _isLoadingDistricts = true);
    try {
      final res = await ApiClient.dio.get('', queryParameters: {'action': 'districts'});
      if (res.data != null && res.data['success'] == true) {
        if (!mounted) return;
        setState(() {
          _districts = res.data['data'] ?? [];
          _isLoadingDistricts = false;
        });
        return;
      }
      _showToast(res.data?['message']?.toString() ?? 'ज़िला सूची लोड नहीं हो सकी', isError: true);
    } catch (_) {
      _showToast('सर्वर से ज़िला सूची लोड नहीं हो सकी', isError: true);
    }
    if (!mounted) return;
    setState(() => _isLoadingDistricts = false);
  }

  // 2. On District Changed -> Reset children and load Tehseels
  Future<void> _onDistrictChanged(String? distId) async {
    if (distId == null) return;
    setState(() {
      _selectedDistrictId = distId;
      _selectedTehseelId = null;
      _selectedBlockId = null;
      _selectedSocietyId = null;
      _selectedSocietyData = null;
      _tehseels = [];
      _blocks = [];
      _societies = [];
      _isLoadingTehseels = true;
    });

    try {
      final res = await ApiClient.dio.get('', queryParameters: {
        'action': 'tehseels',
        'district_id': distId,
      });
      if (res.data != null && res.data['success'] == true) {
        if (!mounted) return;
        setState(() {
          _tehseels = res.data['data'] ?? [];
          _isLoadingTehseels = false;
        });
        return;
      }
      _showToast(res.data?['message']?.toString() ?? 'तहसील सूची लोड नहीं हो सकी', isError: true);
    } catch (_) {
      _showToast('सर्वर से तहसील सूची लोड नहीं हो सकी', isError: true);
    }
    if (!mounted) return;
    setState(() => _isLoadingTehseels = false);
  }

  // 3. On Tehseel Changed -> Reset children and load Blocks
  Future<void> _onTehseelChanged(String? tehId) async {
    if (tehId == null) return;
    setState(() {
      _selectedTehseelId = tehId;
      _selectedBlockId = null;
      _selectedSocietyId = null;
      _selectedSocietyData = null;
      _blocks = [];
      _societies = [];
      _isLoadingBlocks = true;
    });

    try {
      final res = await ApiClient.dio.get('', queryParameters: {
        'action': 'blocks',
        'district_id': _selectedDistrictId,
        'tehseel_id': tehId,
      });
      if (res.data != null && res.data['success'] == true) {
        if (!mounted) return;
        setState(() {
          _blocks = res.data['data'] ?? [];
          _isLoadingBlocks = false;
        });
        return;
      }
      _showToast(res.data?['message']?.toString() ?? 'ब्लॉक सूची लोड नहीं हो सकी', isError: true);
    } catch (_) {
      _showToast('सर्वर से ब्लॉक सूची लोड नहीं हो सकी', isError: true);
    }
    if (!mounted) return;
    setState(() => _isLoadingBlocks = false);
  }

  // 4. On Block Changed -> Reset children and load Societies from test2
  Future<void> _onBlockChanged(String? blockId) async {
    if (blockId == null) return;
    setState(() {
      _selectedBlockId = blockId;
      _selectedSocietyId = null;
      _selectedSocietyData = null;
      _societies = [];
      _isLoadingSocieties = true;
    });

    try {
      final res = await ApiClient.dio.get('', queryParameters: {
        'action': 'pacs',
        'district_id': _selectedDistrictId,
        'tehseel_id': _selectedTehseelId,
        'block_id': blockId,
      });
      if (res.data != null && res.data['success'] == true) {
        if (!mounted) return;
        setState(() {
          _societies = res.data['data'] ?? [];
          _isLoadingSocieties = false;
        });
        return;
      }
      _showToast(res.data?['message']?.toString() ?? 'पैक्स समिति सूची लोड नहीं हो सकी', isError: true);
    } catch (_) {
      _showToast('सर्वर से पैक्स समिति सूची लोड नहीं हो सकी', isError: true);
    }
    if (!mounted) return;
    setState(() => _isLoadingSocieties = false);
  }

  // 5. Handle Login
  Future<void> _handleLogin() async {
    if (_selectedDistrictId == null) {
      _showToast('कृपया पहले ज़िला (District) चुनें', isError: true);
      return;
    }
    if (_selectedTehseelId == null) {
      _showToast('कृपया तहसील (Tehsil) चुनें', isError: true);
      return;
    }
    if (_selectedBlockId == null) {
      _showToast('कृपया ब्लॉक (Block) चुनें', isError: true);
      return;
    }
    if (_selectedSocietyId == null) {
      _showToast('कृपया अपनी पैक्स समिति (Society) चुनें', isError: true);
      return;
    }

    final password = _passwordController.text.trim();
    if (password.isEmpty) {
      _showToast('कृपया पासवर्ड (Password) दर्ज करें', isError: true);
      return;
    }

    setState(() => _isLoggingIn = true);

    try {
      final res = await ApiClient.dio.post('', queryParameters: {
        'action': 'pacs-society-login',
      }, data: {
        'society_id': _selectedSocietyId,
        'password': password,
      });

      if (res.data != null && res.data['success'] == true) {
        final data = res.data['data'] ?? {};
        final soc = data['society'] ?? {};
        final token = data['token'] ?? '';
        await ApiClient.saveAuth(
          token: token,
          pacsId: _selectedSocietyId!,
          userData: soc,
        );

        _showToast('लॉगिन सफल! स्वागत है ${soc['name'] ?? ''}');
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const PacsDashboardScreen()),
            );
          }
        });
        return;
      } else {
        _showToast(res.data?['message'] ?? 'गलत पासवर्ड! कृपया सही पासवर्ड दर्ज करें', isError: true);
      }
    } catch (e) {
      _showToast('सर्वर से कनेक्शन नहीं हो सका, कृपया इंटरनेट व API जांचें', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isLoggingIn = false);
      }
    }
  }

  void _showHelpdeskDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppColors.brandBlueBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.account_balance, color: AppColors.brandBlueMid, size: 28),
            ),
            const SizedBox(height: 12),
            const Text(
              'पैक्स सहायता केंद्र',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'अपने निकटतम पैक्स समिति से संपर्क करें या टोल-फ्री हेल्पलाइन पर कॉल करें',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('टोल-फ्री हेल्पलाइन:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(
                        AppConfig.supportHelpline.isNotEmpty ? AppConfig.supportHelpline : '1800-180-2026',
                        style: const TextStyle(color: AppColors.brandBlueMid, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  if (AppConfig.supportWhatsapp.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('व्हाट्सएप हेल्पलाइन:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        Text(
                          AppConfig.supportWhatsapp,
                          style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ],
                  if (AppConfig.supportEmail.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('सपोर्ट ईमेल:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        Flexible(
                          child: Text(
                            AppConfig.supportEmail,
                            textAlign: TextAlign.end,
                            style: const TextStyle(color: AppColors.brandBlueMid, fontWeight: FontWeight.w700, fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (AppConfig.supportHours.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('सहायता समय:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        Flexible(
                          child: Text(
                            AppConfig.supportHours,
                            textAlign: TextAlign.end,
                            style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w700, fontSize: 12.5),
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
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandBlueMid,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('बंद करें', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 500;
          final double containerWidth = isWide ? 440 : constraints.maxWidth;
          final double containerHeight = isWide
              ? (constraints.maxHeight > 880 ? 860 : constraints.maxHeight)
              : constraints.maxHeight;

          // Vertical positioning aligned cleanly below wave
          final double badgeTop = (containerHeight * 0.38).clamp(305.0, 345.0);
          final double formTop = badgeTop + 40.0;

          return Container(
            width: double.infinity,
            height: double.infinity,
            decoration: isWide && AppConfig.outerBgUrl.isNotEmpty
                ? BoxDecoration(
                    image: DecorationImage(
                      image: NetworkImage(AppConfig.outerBgUrl),
                      fit: BoxFit.cover,
                    ),
                  )
                : null,
            child: Center(
              child: Container(
                width: containerWidth,
                height: containerHeight,
                decoration: BoxDecoration(
                  borderRadius: isWide ? BorderRadius.circular(28) : BorderRadius.zero,
                  boxShadow: isWide
                      ? const [
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 36,
                            offset: Offset(0, 10),
                          ),
                        ]
                      : const [],
                  image: AppConfig.loginBgUrl.isNotEmpty
                      ? DecorationImage(
                          image: NetworkImage(AppConfig.loginBgUrl),
                          fit: BoxFit.fill,
                        )
                      : null,
                ),
                child: ClipRRect(
                  borderRadius: isWide ? BorderRadius.circular(28) : BorderRadius.zero,
                  child: Stack(
                    children: [
                      // =========================================================
                      // 1. FIXED BADGE: पैक्स समिति लॉगिन (PACS Login) (STAYS FIXED!)
                      // =========================================================
                      Positioned(
                        top: badgeTop,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF7ED).withValues(alpha: 0.95),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(color: const Color(0xFFFFB270), width: 1.5),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x22FF7A00),
                                      blurRadius: 14,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.lock_rounded, size: 12, color: Color(0xFFC2410C)),
                                    SizedBox(width: 5),
                                    Text(
                                      'पैक्स समिति लॉगिन (PACS Login)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFFC2410C),
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // =========================================================
                      // 3. SCROLLABLE FORM BELOW BADGE:
                      //    - Dropdowns (District -> Tehsil -> Block -> Society)
                      //    - Password + Remember Me + Login Button (NOT fixed, flows naturally!)
                      //    - White Helpdesk Link at bottom
                      // =========================================================
                      Positioned(
                        top: formTop,
                        left: 24,
                        right: 24,
                        bottom: 0,
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // 1. ज़िला (District) - ALWAYS VISIBLE
                              _buildFieldLabel('ज़िला चुनें (District) *'),
                              const SizedBox(height: 4),
                              _buildDropdownField(
                                hint: 'ज़िला चुनें (District)',
                                icon: Icons.location_city_rounded,
                                value: _selectedDistrictId,
                                isLoading: _isLoadingDistricts,
                                items: _districts.map<DropdownMenuItem<String>>((d) {
                                  return DropdownMenuItem<String>(
                                    value: '${d['id']}',
                                    child: Text(d['name'] ?? '', overflow: TextOverflow.ellipsis),
                                  );
                                }).toList(),
                                onChanged: _onDistrictChanged,
                              ),

                              // 2. तहसील (Tehsil) - SHOWN AFTER DISTRICT IS SELECTED
                              if (_selectedDistrictId != null) ...[
                                const SizedBox(height: 8),
                                _buildFieldLabel('तहसील चुनें (Tehsil) *'),
                                const SizedBox(height: 4),
                                _buildDropdownField(
                                  hint: _isLoadingTehseels ? 'लोड हो रहा है...' : 'तहसील चुनें (Tehsil)',
                                  icon: Icons.account_balance_rounded,
                                  value: _selectedTehseelId,
                                  isLoading: _isLoadingTehseels,
                                  items: _tehseels.map<DropdownMenuItem<String>>((t) {
                                    return DropdownMenuItem<String>(
                                      value: '${t['id']}',
                                      child: Text(t['name'] ?? '', overflow: TextOverflow.ellipsis),
                                    );
                                  }).toList(),
                                  onChanged: _onTehseelChanged,
                                ),
                              ],

                              // 3. विकास खंड (Block) - SHOWN AFTER TEHSIL IS SELECTED
                              if (_selectedTehseelId != null) ...[
                                const SizedBox(height: 8),
                                _buildFieldLabel('विकास खंड चुनें (Block) *'),
                                const SizedBox(height: 4),
                                _buildDropdownField(
                                  hint: _isLoadingBlocks ? 'लोड हो रहा है...' : 'विकास खंड चुनें (Block)',
                                  icon: Icons.domain_rounded,
                                  value: _selectedBlockId,
                                  isLoading: _isLoadingBlocks,
                                  items: _blocks.map<DropdownMenuItem<String>>((b) {
                                    return DropdownMenuItem<String>(
                                      value: '${b['id']}',
                                      child: Text(b['name'] ?? '', overflow: TextOverflow.ellipsis),
                                    );
                                  }).toList(),
                                  onChanged: _onBlockChanged,
                                ),
                              ],

                              // 4. पैक्स समिति (Society) - SHOWN AFTER BLOCK IS SELECTED
                              if (_selectedBlockId != null) ...[
                                const SizedBox(height: 8),
                                _buildFieldLabel('पैक्स समिति चुनें (Society) *'),
                                const SizedBox(height: 4),
                                _buildDropdownField(
                                  hint: _isLoadingSocieties ? 'लोड हो रहा है...' : 'पैक्स समिति चुनें (Society)',
                                  icon: Icons.groups_rounded,
                                  value: _selectedSocietyId,
                                  isLoading: _isLoadingSocieties,
                                  items: _societies.map<DropdownMenuItem<String>>((s) {
                                    return DropdownMenuItem<String>(
                                      value: '${s['id']}',
                                      child: Text(s['name'] ?? '', overflow: TextOverflow.ellipsis),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    setState(() {
                                      _selectedSocietyId = val;
                                      _selectedSocietyData = _societies.firstWhere(
                                        (element) => '${element['id']}' == val,
                                        orElse: () => null,
                                      );
                                    });
                                  },
                                ),
                              ],

                              // 5. पासवर्ड (Password) - FLOWS NATURALLY, NOT FIXED!
                              const SizedBox(height: 8),
                              _buildFieldLabel('पासवर्ड दर्ज करें (Password) *'),
                              const SizedBox(height: 4),
                              Container(
                                height: 44,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFFED7AA), width: 1.3),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x0C000000),
                                      blurRadius: 4,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    const SizedBox(width: 12),
                                    const Icon(Icons.lock_rounded, color: AppColors.brandOrangeDark, size: 20),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TextField(
                                        controller: _passwordController,
                                        obscureText: !_isPasswordVisible,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textHeading,
                                        ),
                                        decoration: const InputDecoration(
                                          border: InputBorder.none,
                                          hintText: 'पासवर्ड दर्ज करें (Password)',
                                          hintStyle: TextStyle(
                                            color: Color(0xFF94A3B8),
                                            fontWeight: FontWeight.w500,
                                            fontSize: 13,
                                          ),
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(vertical: 11),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: Icon(
                                        _isPasswordVisible ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                                        color: AppColors.brandOrangeDark,
                                        size: 20,
                                      ),
                                      onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 5),

                              // 6. Remember Me Checkbox
                              Row(
                                children: [
                                  SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: Checkbox(
                                      value: _rememberMe,
                                      activeColor: AppColors.brandOrangeDark,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                      onChanged: (v) => setState(() => _rememberMe = v ?? true),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'Remember Me',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F2850),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // 7. Login Button - FLOWS NATURALLY, NOT FIXED!
                              Container(
                                width: double.infinity,
                                height: 48,
                                decoration: BoxDecoration(
                                  gradient: AppColors.brandGradient,
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x38FF7A00),
                                      blurRadius: 16,
                                      offset: Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: _isLoggingIn ? null : _handleLogin,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  child: _isLoggingIn
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                                        )
                                      : const Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              'Login (लॉगिन करें)',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w900,
                                                color: Colors.white,
                                                letterSpacing: 0.4,
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            Icon(Icons.arrow_forward_rounded, size: 20, color: Colors.white),
                                          ],
                                        ),
                                ),
                              ),
                              const SizedBox(height: 16),

                              // 8. High-contrast Helpdesk Pill Link
                              Center(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(24),
                                  onTap: _showHelpdeskDialog,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.92),
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(color: Colors.white, width: 1),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x22000000),
                                          blurRadius: 8,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.headset_mic_rounded, size: 15, color: Color(0xFFEA580C)),
                                        SizedBox(width: 6),
                                        Text(
                                          'समस्या है? संपर्क करें।',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.textHeading,
        ),
      ),
    );
  }

  Widget _buildDropdownField({
    required String hint,
    required IconData icon,
    required String? value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?>? onChanged,
    bool isLoading = false,
  }) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFFED7AA),
          width: 1.3,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.brandOrangeDark, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: isLoading
                ? const Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.brandOrangeDark),
                    ),
                  )
                : DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: value,
                      hint: Text(
                        hint,
                        style: const TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AppColors.brandOrangeDark,
                        size: 22,
                      ),
                      items: items,
                      onChanged: onChanged,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
