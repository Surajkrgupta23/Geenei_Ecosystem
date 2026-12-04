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
  bool _loading = false;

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            _isRegister ? 'assets/images/register_bg.webp' : 'assets/images/login_bg.jpg',
            fit: BoxFit.cover,
          ),
          Container(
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
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 6),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 10),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: 420,
                      height: constraints.maxHeight > 600 ? constraints.maxHeight - 10 : null,
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                              if (_isRegister) const SizedBox(height: 32),
                              Center(
                                child: Container(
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
                                  child: Image.asset('assets/images/app_logo.png', width: 66, height: 66),
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Geenei',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppConfig.darkColor),
                              ),
                              const Text(
                                'आपका विश्वसनीय सेवा साथी • Manpower Service Platform',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12, color: Colors.black87, fontWeight: FontWeight.w600),
                              ),
                              if (_isRegister)
                                const SizedBox(height: 38)
                              else
                                const Spacer(flex: 4),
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
                              const SizedBox(height: 18),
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
                              const SizedBox(height: 12),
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
                              if (_isRegister)
                                const Spacer()
                              else ...[
                                const SizedBox(height: 16),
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
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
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
