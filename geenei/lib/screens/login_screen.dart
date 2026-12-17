import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_config.dart';
import '../services/api_service.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _isRegister = false;
  bool _acceptedTerms = false;
  bool _loading = false;
  bool _obscurePassword = true;

  String _appName = AppConfig.appName;
  String _appTagline = AppConfig.appTagline;
  String _loginBgPath = AppConfig.loginBgPath;
  String _registerBgPath = AppConfig.registerBgPath;
  String _appLogoPath = AppConfig.appLogoPath;
  String _termsText = AppConfig.termsText;

  @override
  void initState() {
    super.initState();
    _loadAppSettings();
  }

  Future<void> _loadAppSettings() async {
    await AppConfig.loadDynamicSettings();
    if (!mounted) return;
    setState(() {
      _appName = AppConfig.appName;
      _appTagline = AppConfig.appTagline;
      _loginBgPath = AppConfig.loginBgPath;
      _registerBgPath = AppConfig.registerBgPath;
      _appLogoPath = AppConfig.appLogoPath;
      _termsText = AppConfig.termsText;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_isRegister && !_acceptedTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('कृपया नियम व शर्तें (Terms & Conditions) स्वीकार करें।')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final res = _isRegister
          ? await ApiService.post('customer-register', {
              'name': _nameCtrl.text.trim(),
              'phone': _phoneCtrl.text.trim(),
              'email': _emailCtrl.text.trim(),
              'password': _passCtrl.text,
            })
          : await ApiService.post('customer-login', {
              'identifier': _phoneCtrl.text.trim(),
              'password': _passCtrl.text,
            });

      if (res['success'] == true && mounted) {
        final customer = res['data']['customer'] as Map<String, dynamic>;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('customer_json', jsonEncode(customer));
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => HomeScreen(customer: customer)),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message'] ?? 'Authentication failed')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Network error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _fieldDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600),
      floatingLabelStyle: const TextStyle(
        color: Colors.black,
        fontWeight: FontWeight.w900,
        fontSize: 16,
      ),
      prefixIcon: Icon(icon, color: AppConfig.primaryColor),
      filled: true,
      fillColor: Colors.white,
      errorStyle: const TextStyle(
        color: Color(0xFFB91C1C),
        fontWeight: FontWeight.bold,
        backgroundColor: Colors.white,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppConfig.primaryColor, width: 1.5),
      ),
    );
  }

  void _showHelpdeskDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.headset_mic_rounded, color: AppConfig.primaryColor),
            SizedBox(width: 8),
            Text('ग्राहक सहायता केंद्र', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          ],
        ),
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (AppConfig.supportHelpline.isNotEmpty)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('टोल-फ्री हेल्पलाइन:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    Text(AppConfig.supportHelpline, style: const TextStyle(color: AppConfig.blueColor, fontWeight: FontWeight.w800)),
                  ],
                ),
              if (AppConfig.supportWhatsapp.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('व्हाट्सएप हेल्पलाइन:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    Text(AppConfig.supportWhatsapp, style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.w800)),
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
                        style: const TextStyle(color: AppConfig.blueColor, fontWeight: FontWeight.w700, fontSize: 12.5),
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
                        style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: AppConfig.primaryColor, foregroundColor: Colors.white),
            child: const Text('बंद करें'),
          ),
        ],
      ),
    );
  }

  void _showTermsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('नियम व शर्तें (Terms & Conditions)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: SingleChildScrollView(
          child: Text(
            _termsText,
            style: const TextStyle(fontSize: 13.5, height: 1.5),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('बंद करें'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() => _acceptedTerms = true);
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppConfig.primaryColor, foregroundColor: Colors.white),
            child: const Text('स्वीकार करें'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final keyboardOpen = bottomInset > 0;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: Image.network(
              AppConfig.resolveImageUrl(_isRegister ? _registerBgPath : _loginBgPath),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    AppConfig.primaryColor.withValues(alpha: 0.25),
                  ],
                  stops: const [0.0, 0.65, 1.0],
                ),
              ),
            ),
          ),
          // Fixed Top Brand Header (Logo + App Name + Tagline) - never moves on keyboard
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.white.withValues(alpha: 0.8),
                            blurRadius: 24,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: Image.network(
                        AppConfig.resolveImageUrl(_appLogoPath),
                        width: 66,
                        height: 66,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const SizedBox(width: 66, height: 66),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _appName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppConfig.darkColor),
                    ),
                    Text(
                      _appTagline,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: Colors.black87, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Bottom-anchored Form Area (keeps workers photo completely clear)
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const topHeaderReserve = 148.0;
                final effectiveBottomInset = keyboardOpen
                    ? (bottomInset - 80.0).clamp(0.0, double.infinity)
                    : 0.0;
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(24, topHeaderReserve, 24, 14 + effectiveBottomInset),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - topHeaderReserve - 14 - effectiveBottomInset)
                          .clamp(0.0, double.infinity),
                    ),
                    child: Align(
                      alignment: _isRegister ? Alignment.topCenter : Alignment.bottomCenter,
                      child: SizedBox(
                        width: 420,
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Creative Login / Register Header above inputs
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _isRegister ? 'Create Account' : 'Welcome Back',
                                    style: const TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w900,
                                      color: AppConfig.darkColor,
                                      letterSpacing: -0.3,
                                      shadows: [
                                        Shadow(color: Colors.white, blurRadius: 10),
                                        Shadow(color: Colors.white, blurRadius: 4),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _isRegister
                                        ? 'Fill your details to get started with Geenei'
                                        : 'Sign in with your phone or email to continue',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade800,
                                      fontWeight: FontWeight.w700,
                                      shadows: const [
                                        Shadow(color: Colors.white, blurRadius: 10),
                                        Shadow(color: Colors.white, blurRadius: 4),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Container(
                                    width: 38,
                                    height: 3.5,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      gradient: const LinearGradient(
                                        colors: [AppConfig.blueColor, AppConfig.primaryColor],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (_isRegister) ...[
                                TextFormField(
                                  controller: _nameCtrl,
                                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppConfig.darkColor),
                                  decoration: _fieldDecoration('Full Name', Icons.person_outline),
                                  validator: (v) => (v == null || v.trim().length < 2)
                                      ? 'Please enter your full name'
                                      : null,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppConfig.darkColor),
                                  decoration: _fieldDecoration('Phone Number', Icons.phone_android),
                                  validator: (v) {
                                    final s = v?.trim() ?? '';
                                    if (s.length < 10) return 'Enter a valid 10-digit phone number';
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _emailCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppConfig.darkColor),
                                  decoration: _fieldDecoration('Email Address (Optional)', Icons.email_outlined),
                                  validator: (v) {
                                    final s = v?.trim() ?? '';
                                    if (s.isNotEmpty && (!s.contains('@') || !s.contains('.'))) {
                                      return 'Enter a valid email address';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
                              ] else ...[
                                TextFormField(
                                  controller: _phoneCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppConfig.darkColor),
                                  decoration: _fieldDecoration('Phone or Email', Icons.phone_android),
                                  validator: (v) => (v == null || v.trim().isEmpty)
                                      ? 'Enter your phone or email'
                                      : null,
                                ),
                                const SizedBox(height: 10),
                              ],
                              TextFormField(
                                controller: _passCtrl,
                                obscureText: _obscurePassword,
                                style: const TextStyle(fontWeight: FontWeight.w600, color: AppConfig.darkColor),
                                decoration: _fieldDecoration('Password', Icons.lock_outline).copyWith(
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                      color: Colors.grey.shade600,
                                      size: 20,
                                    ),
                                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                  ),
                                ),
                                validator: (v) => (v == null || v.length < 4)
                                    ? 'Password must be at least 4 characters'
                                    : null,
                              ),
                              const SizedBox(height: 10),
                              if (_isRegister) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.90),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      Checkbox(
                                        value: _acceptedTerms,
                                        activeColor: AppConfig.primaryColor,
                                        onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
                                      ),
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: _showTermsDialog,
                                          child: RichText(
                                            text: const TextSpan(
                                              style: TextStyle(fontSize: 12.5, color: AppConfig.darkColor),
                                              children: [
                                                TextSpan(text: 'मैं '),
                                                TextSpan(
                                                  text: 'नियम व शर्तें (Terms & Conditions)',
                                                  style: TextStyle(
                                                    color: AppConfig.primaryColor,
                                                    fontWeight: FontWeight.bold,
                                                    decoration: TextDecoration.underline,
                                                  ),
                                                ),
                                                TextSpan(text: ' स्वीकार करता/करती हूँ।'),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              Container(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [AppConfig.blueColor, AppConfig.primaryColor],
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppConfig.primaryColor.withValues(alpha: 0.35),
                                      blurRadius: 12,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: _loading ? null : _submit,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 13),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  child: Text(
                                    _loading ? 'Please wait...' : (_isRegister ? 'Register' : 'Login'),
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () {
                                  _formKey.currentState?.reset();
                                  setState(() => _isRegister = !_isRegister);
                                },
                                child: RichText(
                                  text: TextSpan(
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                    children: [
                                      TextSpan(
                                        text: _isRegister ? 'Already have an account? ' : 'New here? ',
                                        style: const TextStyle(color: AppConfig.darkColor),
                                      ),
                                      TextSpan(
                                        text: _isRegister ? 'Login' : 'Create Account',
                                        style: const TextStyle(color: AppConfig.primaryColor, fontWeight: FontWeight.w800),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Center(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(24),
                                  onTap: _showHelpdeskDialog,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.92),
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(color: Colors.white, width: 1),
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
                                      children: [
                                        Icon(Icons.headset_mic_rounded, size: 15, color: AppConfig.primaryColor),
                                        SizedBox(width: 6),
                                        Text(
                                          'समस्या है? संपर्क करें।',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: AppConfig.darkColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (!_isRegister && !keyboardOpen) ...[
                                const SizedBox(height: 6),
                                const Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                                  children: [
                                    _TrustBadge(
                                      icon: Icons.engineering_rounded,
                                      color: AppConfig.blueColor,
                                      label: 'सही व्यक्ति\nसही काम',
                                    ),
                                    _TrustBadge(
                                      icon: Icons.verified_user_rounded,
                                      color: Color(0xFF059669),
                                      label: 'सुरक्षित और\nविश्वसनीय',
                                    ),
                                    _TrustBadge(
                                      icon: Icons.electric_bolt_rounded,
                                      color: AppConfig.primaryColor,
                                      label: 'तेज़ एवं\nआसान बुकिंग',
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 4),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          ],
      ),
    );
  }
}

class _TrustBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  const _TrustBadge({required this.icon, required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Container(
          width: 82,
          height: 50,
          margin: const EdgeInsets.only(top: 17),
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: Colors.white.withValues(alpha: 0.78),
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(
                color: AppConfig.darkColor,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          child: Icon(
            icon,
            size: 34,
            color: color,
            shadows: [
              Shadow(
                color: color.withValues(alpha: 0.45),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
              const Shadow(
                color: Colors.white,
                blurRadius: 5,
                offset: Offset(0, -1),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
