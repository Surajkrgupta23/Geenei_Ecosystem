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

  String _appName = 'Geenei';
  String _appTagline = 'आपका विश्वसनीय सेवा साथी • Manpower Service Platform';
  String _loginBgPath = 'assets/images/customer_login_bg.webp';
  String _registerBgPath = 'assets/images/register_bg.webp';
  String _appLogoPath = 'assets/images/app_logo.png';
  String _termsText =
      '1. Geenei प्लेटफॉर्म पर दी गई सेवाएं सत्यापित सेवा साथियों द्वारा प्रदान की जाती हैं।\n\n'
      '2. बुकिंग कन्फर्म करने के बाद सेवा के समय सही पता और Start OTP साझा करना अनिवार्य है।\n\n'
      '3. सेवा शुल्क और GST बुकिंग के समय दिखाए गए रेट कार्ड के अनुसार लागू होंगे।\n\n'
      '4. आपका मोबाइल नंबर और लोकेशन केवल सेवा प्रदाता को असाइन करने व लाइव ट्रैकिंग के लिए उपयोग की जाएगी।';

  @override
  void initState() {
    super.initState();
    _loadAppSettings();
  }

  Future<void> _loadAppSettings() async {
    try {
      final res = await ApiService.get('app-settings');
      if (mounted && res['success'] == true && res['data'] is Map) {
        final d = Map<String, dynamic>.from(res['data'] as Map);
        setState(() {
          if ((d['customer_app_name'] ?? '').toString().trim().isNotEmpty) {
            _appName = d['customer_app_name'].toString().trim();
          }
          if ((d['customer_app_tagline'] ?? '').toString().trim().isNotEmpty) {
            _appTagline = d['customer_app_tagline'].toString().trim();
          }
          if ((d['customer_login_bg_image'] ?? '').toString().trim().isNotEmpty) {
            _loginBgPath = d['customer_login_bg_image'].toString().trim();
          }
          if ((d['customer_register_bg_image'] ?? '').toString().trim().isNotEmpty) {
            _registerBgPath = d['customer_register_bg_image'].toString().trim();
          }
          if ((d['customer_app_logo'] ?? '').toString().trim().isNotEmpty) {
            _appLogoPath = d['customer_app_logo'].toString().trim();
          }
          if ((d['customer_terms_text'] ?? '').toString().trim().isNotEmpty) {
            _termsText = d['customer_terms_text'].toString().trim();
          }
        });
      }
    } catch (_) {
      // Keep local defaults seamlessly on network failure
    }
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
              errorBuilder: (_, __, ___) => Image.asset(
                _isRegister ? 'assets/images/register_bg.webp' : 'assets/images/login_bg.webp',
                fit: BoxFit.cover,
              ),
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
                padding: EdgeInsets.only(top: _isRegister ? 20 : 8),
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
                        errorBuilder: (_, __, ___) =>
                            Image.asset('assets/images/app_logo.png', width: 66, height: 66),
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

          // Scrollable Form Area (no card) - only inputs move slightly above keyboard
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const topHeaderReserve = 148.0;
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(24, topHeaderReserve, 24, 12 + bottomInset),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - topHeaderReserve - 12 - bottomInset).clamp(0.0, double.infinity),
                    ),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: SizedBox(
                        width: 420,
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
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
                                const SizedBox(height: 12),
                              ],
                              TextFormField(
                                controller: _passCtrl,
                                obscureText: true,
                                style: const TextStyle(fontWeight: FontWeight.w600, color: AppConfig.darkColor),
                                decoration: _fieldDecoration('Password', Icons.lock_outline),
                                validator: (v) => (v == null || v.length < 4)
                                    ? 'Password must be at least 4 characters'
                                    : null,
                              ),
                              const SizedBox(height: 12),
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
                                    padding: const EdgeInsets.symmetric(vertical: 15),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  child: Text(
                                    _loading ? 'Please wait...' : (_isRegister ? 'Register' : 'Login'),
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextButton(
                                onPressed: () {
                                  _formKey.currentState?.reset();
                                  setState(() => _isRegister = !_isRegister);
                                },
                                child: Text(
                                  _isRegister ? 'Already have an account? Login' : 'New here? Create Account',
                                  style: const TextStyle(color: AppConfig.darkColor, fontWeight: FontWeight.bold),
                                ),
                              ),
                              if (!_isRegister && !keyboardOpen) ...[
                                const SizedBox(height: 10),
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
                              const SizedBox(height: 6),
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
