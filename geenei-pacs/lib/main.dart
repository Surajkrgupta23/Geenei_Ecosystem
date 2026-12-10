import 'dart:async';
import 'package:flutter/material.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/services/firebase_service.dart';
import 'core/widgets/gennie_logo_loader.dart';
import 'features/auth/presentation/pacs_login_screen.dart';
import 'features/dashboard/presentation/pacs_dashboard_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppFirebaseService.initializeCore();
  runApp(const PacsApp());
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(AppFirebaseService.initializeDeferred());
  });
}

class PacsApp extends StatefulWidget {
  const PacsApp({super.key});

  @override
  State<PacsApp> createState() => _PacsAppState();
}

class _PacsAppState extends State<PacsApp> {
  bool _authChecked = false;
  bool _splashDone = false;
  bool _isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    unawaited(AppConfig.loadDynamicSettings().then((_) {
      if (mounted) setState(() {});
    }));
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    final token = await ApiClient.getToken();
    if (mounted) {
      setState(() {
        _isLoggedIn = token != null && token.isNotEmpty;
        _authChecked = true;
      });
    }
  }

  void _onSplashComplete() {
    if (mounted && !_splashDone) {
      setState(() => _splashDone = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      navigatorObservers: AppFirebaseService.navigatorObservers,
      theme: ThemeData(
        fontFamily: 'Plus Jakarta Sans',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF004DB8),
          primary: const Color(0xFF004DB8),
          secondary: const Color(0xFFFF5E00),
        ),
        useMaterial3: true,
      ),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        child: (!_authChecked || !_splashDone)
            ? GennieSplashScreen(
                key: const ValueKey('gennie_splash'),
                onSplashComplete: _onSplashComplete,
              )
            : (_isLoggedIn
                ? const PacsDashboardScreen(key: ValueKey('pacs_dashboard'))
                : const PacsLoginScreen(key: ValueKey('pacs_login'))),
      ),
    );
  }
}
