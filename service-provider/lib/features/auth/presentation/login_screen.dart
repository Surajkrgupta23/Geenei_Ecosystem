import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import '../../../core/constants/colors.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/firebase_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/app_logo.dart';
import '../../dashboard/presentation/dashboard_screen.dart';
import '../../verification/presentation/pending_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _phoneFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();
  final GlobalKey _phoneFieldKey = GlobalKey();
  final GlobalKey _passwordFieldKey = GlobalKey();
  bool _obscurePassword = true;
  bool _isLoading = false;
  double _lastBottomInset = 0.0;
  double _fullPortraitHeight = 0.0;
  double _lastConstraintHeight = 0.0;
  double _lastWidth = 0.0;

  @override
  void initState() {
    super.initState();
    _phoneFocusNode.addListener(_onFocusChanged);
    _passwordFocusNode.addListener(_onFocusChanged);
    AppConfig.loadDynamicSettings().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _onFocusChanged() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToActiveField(animate: true);
    });
  }

  void _scrollToActiveField({required bool animate}) {
    if (!mounted || !_scrollController.hasClients) return;
    final GlobalKey? targetKey = _phoneFocusNode.hasFocus
        ? _phoneFieldKey
        : (_passwordFocusNode.hasFocus ? _passwordFieldKey : null);
    final targetCtx = targetKey?.currentContext;
    if (targetCtx == null) return;

    final renderObject = targetCtx.findRenderObject();
    if (renderObject == null) return;

    final viewport = RenderAbstractViewport.of(renderObject);
    final double maxScroll = _scrollController.position.maxScrollExtent;
    if (maxScroll <= 0) return;

    final double revealEnd = viewport.getOffsetToReveal(renderObject, 1.0).offset.clamp(0.0, maxScroll);
    final double revealStart = viewport.getOffsetToReveal(renderObject, 0.0).offset.clamp(0.0, maxScroll);
    final double current = _scrollController.offset;

    double? target;
    if (current < revealEnd) {
      target = revealEnd;
    } else if (current > revealStart) {
      target = revealStart;
    }

    if (target != null && (target - current).abs() > 1.0) {
      if (animate) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scrollController.jumpTo(target);
      }
    }
  }

  @override
  void dispose() {
    _phoneFocusNode.removeListener(_onFocusChanged);
    _passwordFocusNode.removeListener(_onFocusChanged);
    _phoneFocusNode.dispose();
    _passwordFocusNode.dispose();
    _scrollController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loginWithPassword() async {
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;

    if (phone.length != 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('कृपया 10 अंकों का मान्य मोबाइल नंबर दर्ज करें')),
      );
      return;
    }

    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('कृपया अपना पासवर्ड दर्ज करें')),
      );
      return;
    }

    setState(() => _isLoading = true);
    AppFirebaseService.logEvent('login_attempt', parameters: {'method': 'password'});
    try {
      final response = await ApiClient.dio.post(
        '',
        queryParameters: {'action': ApiEndpoints.login},
        data: {
          'login_id': phone,
          'phone': phone,
          'password': password,
          if (NotificationService.fcmToken != null && NotificationService.fcmToken!.isNotEmpty)
            'fcm_token': NotificationService.fcmToken,
        },
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      final data = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : null;

      if (data != null && data['success'] == true) {
        final token = data['data']?['auth_token'];
        final status = data['data']?['status'] ?? data['data']?['provider']?['verification_status'];
        final provider = data['data']?['provider'];

        AppFirebaseService.logEvent('login_success', parameters: {
          'status': (status ?? 'pending_verification').toString(),
        });
        AppFirebaseService.triggerInAppEvent('user_logged_in');

        if (token != null) {
          await ApiClient.saveToken(token.toString());
          NotificationService.ensureTokenSynced();
        }
        if (provider != null) {
          final provMap = provider is Map<String, dynamic>
              ? provider
              : Map<String, dynamic>.from(provider as Map);
          await ApiClient.saveProvider(provMap);
        }

        if (!mounted) return;
        if (status == 'verified' || status == 'approved') {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const DashboardScreen()),
            (route) => false,
          );
        } else {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
              builder: (_) => PendingScreen(
                phone: phone,
                initialProviderData: provider is Map<String, dynamic>
                    ? provider
                    : (provider is Map ? Map<String, dynamic>.from(provider) : null),
              ),
            ),
            (route) => false,
          );
        }
      } else {
        final msg = data?['message'] ?? 'लॉगिन विफल। कृपया मोबाइल नंबर और पासवर्ड जांचें।';
        AppFirebaseService.logEvent('login_failed', parameters: {
          'reason': msg.toString(),
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg.toString())),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('त्रुटि: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bool bottomInsetChanged = (bottomInset - _lastBottomInset).abs() > 0.5;
    final bool keyboardClosing = _lastBottomInset > 20 && bottomInset <= 20;
    final bool keyboardGrowing = bottomInset > _lastBottomInset && bottomInset > 0;
    _lastBottomInset = bottomInset;

    if (keyboardClosing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (FocusManager.instance.primaryFocus != null) {
          FocusManager.instance.primaryFocus?.unfocus();
        }
        if (_scrollController.hasClients && _scrollController.offset > 0) {
          _scrollController.animateTo(
            0.0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    } else if (keyboardGrowing && (_phoneFocusNode.hasFocus || _passwordFocusNode.hasFocus)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToActiveField(animate: false);
      });
    } else if (bottomInsetChanged && bottomInset == 0 && _scrollController.hasClients && _scrollController.offset > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(0.0);
        }
      });
    }

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: const Color(0xFFF1F5F9),
        // Preserve exact full-height background canvas without squishing; scroll cleanly above keyboard
        resizeToAvoidBottomInset: false,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 500;
            if (!isWide) {
              if ((constraints.maxWidth - _lastWidth).abs() > 40 || _fullPortraitHeight <= 0) {
                _fullPortraitHeight = constraints.maxHeight;
                _lastConstraintHeight = constraints.maxHeight;
                _lastWidth = constraints.maxWidth;
              } else {
                _fullPortraitHeight = math.max(_fullPortraitHeight, constraints.maxHeight);
                final bool hasFocus = _phoneFocusNode.hasFocus || _passwordFocusNode.hasFocus;
                if (constraints.maxHeight < _lastConstraintHeight - 40 && hasFocus) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    _scrollToActiveField(animate: true);
                  });
                } else if (constraints.maxHeight > _lastConstraintHeight + 40 &&
                    constraints.maxHeight >= _fullPortraitHeight - 40) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && _scrollController.hasClients && _scrollController.offset > 0) {
                      _scrollController.animateTo(
                        0.0,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                      );
                    }
                  });
                }
                _lastConstraintHeight = constraints.maxHeight;
              }
            }

            final double containerWidth = isWide ? 420 : constraints.maxWidth;
            final double containerHeight = isWide
                ? (constraints.maxHeight > 840 ? 820 : constraints.maxHeight - 24)
                : _fullPortraitHeight;
            final bool isKeyboardOpen = !isWide &&
                (bottomInset > 20 || (constraints.maxHeight < _fullPortraitHeight - 90));

            return Container(
              width: double.infinity,
              height: double.infinity,
              decoration: isWide
                  ? BoxDecoration(
                      image: DecorationImage(
                        image: _resolveImageProvider(AppConfig.registerBgUrl, 'assets/images/register_bg.webp'),
                        fit: BoxFit.fill,
                        alignment: Alignment.topCenter,
                      ),
                    )
                  : null,
              child: Center(
                child: Container(
                  width: containerWidth,
                  height: isWide ? containerHeight : constraints.maxHeight,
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
                  ),
                  child: ClipRRect(
                    borderRadius: isWide ? BorderRadius.circular(28) : BorderRadius.zero,
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        // Background Image: 100% FIXED in place (never scrolls up/down, never squishes)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: containerHeight,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              image: DecorationImage(
                                image: _resolveImageProvider(AppConfig.loginBgUrl, 'assets/images/login_bg.webp'),
                                fit: BoxFit.fill,
                                alignment: Alignment.topCenter,
                              ),
                            ),
                          ),
                        ),

                        // Foreground Layer: ONLY inputs/content scroll smoothly above the keyboard
                        Positioned.fill(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: isWide ? 0 : bottomInset),
                            child: SingleChildScrollView(
                              controller: _scrollController,
                              physics: isKeyboardOpen
                                  ? const ClampingScrollPhysics()
                                  : const NeverScrollableScrollPhysics(),
                              child: SizedBox(
                                width: containerWidth,
                                height: containerHeight,
                                child: SafeArea(
                                  child: Column(
                            children: [
                              const SizedBox(height: 6),

                              // App Logo: 100% dynamic from DB via AppConfig.appLogoUrl (no hardcoded fallback)
                              const AppLogo(
                                width: 80,
                                height: 62,
                                fit: BoxFit.contain,
                              ),
                              const SizedBox(height: 2),

                              // App Name
                              Text(
                                AppConfig.appName,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.textHeading,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 2),

                              // App Tagline: 100% Dynamic from API / Database
                              if (AppConfig.appTagline.trim().isNotEmpty) ...[
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: AppConfig.appTagline
                                        .trim()
                                        .split('\n')
                                        .map((line) => line.trim())
                                        .where((line) => line.isNotEmpty)
                                        .map(
                                          (line) => Text(
                                            line,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w900,
                                              color: Color(0xFF0F172A),
                                              letterSpacing: 0.15,
                                              height: 1.3,
                                              shadows: [
                                                Shadow(
                                                  color: Colors.white,
                                                  blurRadius: 4,
                                                  offset: Offset(0, 1),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                              ],

                              // Dynamic clearance: always preserves normal hero layout below workers & wave
                              SizedBox(
                                height: (containerHeight * 0.52 - 115.0).clamp(
                                  6.0,
                                  (containerHeight - 135.0 - 335.0 > 6.0 ? containerHeight - 135.0 - 335.0 : 6.0),
                                ),
                              ),

                              // Form Section: placed in the white area strictly below the wave
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 22),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Title: pure bold text without container / span / badge
                                    const Text(
                                      'सेवा साथी लॉगिन पोर्टल',
                                      style: TextStyle(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.textHeading,
                                        letterSpacing: 0.2,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 10),

                                    // Field 1: Phone (smoothly clears keyboard when focused)
                                    Padding(
                                      key: _phoneFieldKey,
                                      padding: const EdgeInsets.only(bottom: 14),
                                      child: TextField(
                                        controller: _phoneController,
                                        focusNode: _phoneFocusNode,
                                        keyboardType: TextInputType.phone,
                                        textInputAction: TextInputAction.next,
                                        onSubmitted: (_) => _passwordFocusNode.requestFocus(),
                                        maxLength: 10,
                                        scrollPadding: const EdgeInsets.only(bottom: 18),
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textHeading,
                                          letterSpacing: 0.8,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: 'मोबाइल नंबर (Mobile Number) *',
                                          labelStyle: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF64748B),
                                          ),
                                          floatingLabelStyle: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.brandOrange,
                                          ),
                                          hintText: '98XXXXXXXX',
                                          hintStyle: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: Color(0xFF94A3B8),
                                            letterSpacing: 0.5,
                                          ),
                                          counterText: '',
                                          prefixIcon: const Icon(Icons.phone_android_rounded, color: AppColors.brandOrange, size: 19),
                                          filled: true,
                                          fillColor: Colors.white,
                                          isDense: true,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(12),
                                            borderSide: const BorderSide(color: Color(0xFFFED7AA), width: 1.2),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(12),
                                            borderSide: const BorderSide(color: Color(0xFFFED7AA), width: 1.2),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(12),
                                            borderSide: const BorderSide(color: AppColors.brandOrange, width: 1.8),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Field 2: Password (smoothly clears keyboard when focused)
                                    Padding(
                                      key: _passwordFieldKey,
                                      padding: const EdgeInsets.only(bottom: 14),
                                      child: TextField(
                                        controller: _passwordController,
                                        focusNode: _passwordFocusNode,
                                        obscureText: _obscurePassword,
                                        textInputAction: TextInputAction.done,
                                        onSubmitted: (_) => _loginWithPassword(),
                                        scrollPadding: const EdgeInsets.only(bottom: 18),
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textHeading,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: 'पासवर्ड (Password) *',
                                          labelStyle: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF64748B),
                                          ),
                                          floatingLabelStyle: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.brandOrange,
                                          ),
                                          hintText: 'पासवर्ड दर्ज करें',
                                          hintStyle: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: Color(0xFF94A3B8),
                                          ),
                                          prefixIcon: const Icon(Icons.lock_outline_rounded, color: AppColors.brandOrange, size: 19),
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              _obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                                              color: const Color(0xFF94A3B8),
                                              size: 19,
                                            ),
                                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                          ),
                                          filled: true,
                                          fillColor: Colors.white,
                                          isDense: true,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(12),
                                            borderSide: const BorderSide(color: Color(0xFFFED7AA), width: 1.2),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(12),
                                            borderSide: const BorderSide(color: Color(0xFFFED7AA), width: 1.2),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(12),
                                            borderSide: const BorderSide(color: AppColors.brandOrange, width: 1.8),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Login Button
                                    Container(
                                      width: double.infinity,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            Color(0xFFFFA03A), // Radiant golden amber
                                            Color(0xFFFF6D00), // Rich primary orange
                                            Color(0xFFFF4500), // Punchy fiery orange
                                            Color(0xFFDE2A00), // Deep ruby warm edge
                                          ],
                                          stops: [0.0, 0.35, 0.72, 1.0],
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.32),
                                          width: 1.2,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0xFFFF5E00).withValues(alpha: 0.45),
                                            blurRadius: 18,
                                            offset: const Offset(0, 7),
                                            spreadRadius: 0,
                                          ),
                                          BoxShadow(
                                            color: const Color(0xFFFFA03A).withValues(alpha: 0.24),
                                            blurRadius: 28,
                                            offset: const Offset(0, 12),
                                            spreadRadius: -4,
                                          ),
                                        ],
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: _isLoading ? null : _loginWithPassword,
                                          borderRadius: BorderRadius.circular(14),
                                          splashColor: Colors.white.withValues(alpha: 0.25),
                                          highlightColor: Colors.white.withValues(alpha: 0.12),
                                          child: Center(
                                            child: _isLoading
                                                ? const SizedBox(
                                                    width: 22,
                                                    height: 22,
                                                    child: CircularProgressIndicator(
                                                      color: Colors.white,
                                                      strokeWidth: 2.4,
                                                    ),
                                                  )
                                                : Row(
                                                    mainAxisAlignment: MainAxisAlignment.center,
                                                    children: [
                                                      const Text(
                                                        'लॉगिन करें (Login)',
                                                        style: TextStyle(
                                                          fontSize: 15.5,
                                                          fontWeight: FontWeight.w900,
                                                          color: Colors.white,
                                                          letterSpacing: 0.4,
                                                          shadows: [
                                                            Shadow(
                                                              color: Color(0x38000000),
                                                              offset: Offset(0, 1),
                                                              blurRadius: 3,
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(width: 10),
                                                      Container(
                                                        padding: const EdgeInsets.all(4.5),
                                                        decoration: BoxDecoration(
                                                          color: Colors.white.withValues(alpha: 0.22),
                                                          shape: BoxShape.circle,
                                                          border: Border.all(
                                                            color: Colors.white.withValues(alpha: 0.45),
                                                            width: 1,
                                                          ),
                                                        ),
                                                        child: const Icon(
                                                          Icons.arrow_forward_rounded,
                                                          size: 15,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),

                                    // Register Button
                                    InkWell(
                                      onTap: () {
                                        AppFirebaseService.logEvent('registration_started', parameters: {'source': 'login_screen'});
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(builder: (_) => const RegisterScreen()),
                                        );
                                      },
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        width: double.infinity,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFFF7ED),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
                                        ),
                                        child: const Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.person_add_alt_1_rounded, size: 16, color: Color(0xFFEA580C)),
                                            SizedBox(width: 6),
                                            Text(
                                              'नया पार्टनर रजिस्ट्रेशन (Register as Partner)',
                                              style: TextStyle(
                                                color: Color(0xFFEA580C),
                                                fontWeight: FontWeight.w800,
                                                fontSize: 12.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),

                                    // "या" separator
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x0A000000),
                                            blurRadius: 4,
                                            offset: Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                      child: const Text(
                                        'या',
                                        style: TextStyle(fontSize: 11, color: Color(0xFF475569), fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    const SizedBox(height: 6),

                                    // Support Help Center button: 100% visible solid white card
                                    InkWell(
                                      onTap: () => _showSupportSheet(context),
                                      borderRadius: BorderRadius.circular(20),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6.5),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(20),
                                          border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
                                          boxShadow: const [
                                            BoxShadow(
                                              color: Color(0x1C000000),
                                              blurRadius: 6,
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
                                              'किसी समस्या है? सहायता केंद्र से संपर्क करें',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w900,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],
                          ),
                        ),
                      ),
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
      ),
    );
  }

  ImageProvider _resolveImageProvider(String path, String defaultAsset) {
    // Standard bundled background assets load instantly from local app assets without network/CORS issues
    if (path.isEmpty ||
        path.contains('login_bg') ||
        path.contains('register_bg')) {
      return AssetImage(defaultAsset);
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      final normalized = AppConfig.normalizeAssetUrl(path);
      return NetworkImage(normalized);
    }
    return AssetImage(path.isNotEmpty ? path : defaultAsset);
  }

  void _showSupportSheet(BuildContext context) {
    AppFirebaseService.logEvent('support_contact_tapped', parameters: {'source': 'login_screen'});
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.brandOrange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.support_agent_rounded, color: AppColors.brandOrange, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'सेवा साथी सहायता केंद्र',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                        ),
                        Text(
                          AppConfig.supportHours,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildSupportTile(
              icon: Icons.phone_in_talk_rounded,
              title: 'टोल-फ्री हेल्पलाइन नंबर',
              value: AppConfig.supportHelpline,
              iconColor: const Color(0xFF10B981),
            ),
            const SizedBox(height: 12),
            _buildSupportTile(
              icon: Icons.chat_rounded,
              title: 'व्हाट्सएप सपोर्ट',
              value: AppConfig.supportWhatsapp,
              iconColor: const Color(0xFF059669),
            ),
            const SizedBox(height: 12),
            _buildSupportTile(
              icon: Icons.email_rounded,
              title: 'आधिकारिक ईमेल सपोर्ट',
              value: AppConfig.supportEmail,
              iconColor: const Color(0xFF2563EB),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildSupportTile({
    required IconData icon,
    required String title,
    required String value,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                SelectableText(
                  value,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
