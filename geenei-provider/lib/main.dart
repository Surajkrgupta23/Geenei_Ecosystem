import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/config/app_config.dart';
import 'core/constants/api_endpoints.dart';
import 'core/constants/colors.dart';
import 'core/navigation/app_navigation.dart';
import 'core/network/api_client.dart';
import 'core/services/firebase_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/remote_config_service.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/verification/presentation/pending_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.initializeCore();
  runApp(const CooperativeClapApp());
}

class CooperativeClapApp extends StatefulWidget {
  const CooperativeClapApp({super.key});

  @override
  State<CooperativeClapApp> createState() => _CooperativeClapAppState();
}

class _CooperativeClapAppState extends State<CooperativeClapApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    RemoteConfigService.configVersion.addListener(_onRemoteConfigUpdated);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await AppFirebaseService.initializeDeferred();
      AppConfig.applyRemoteConfigOverrides();
    });
  }

  @override
  void dispose() {
    RemoteConfigService.configVersion.removeListener(_onRemoteConfigUpdated);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onRemoteConfigUpdated() {
    AppConfig.applyRemoteConfigOverrides();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(AppFirebaseService.triggerForegroundEvent());
      unawaited(RemoteConfigService.refreshInBackground());
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '${AppConfig.appName} - सेवा साथी',
      debugShowCheckedModeBanner: false,
      navigatorKey: AppNavigation.navigatorKey,
      navigatorObservers: AppFirebaseService.navigatorObservers,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.brandOrange,
          primary: AppColors.brandOrange,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.textHeading,
          elevation: 0,
        ),
      ),
      builder: (context, child) {
        // Global Remote Config Maintenance / Force Update Gate
        final bool isMaintenance = RemoteConfigService.maintenanceMode;
        final bool needsForceUpdate = RemoteConfigService.forceUpdateRequired ||
            RemoteConfigService.isVersionBelowMinimum(
              AppConfig.appVersion,
              RemoteConfigService.minSupportedVersion,
            );

        if (isMaintenance) {
          return _RemoteGateScreen(
            icon: Icons.build_circle_rounded,
            title: 'रखरखाव जारी है (Maintenance)',
            message: RemoteConfigService.maintenanceMessage,
            buttonText: 'पुनः जांचें (Retry)',
            onAction: () async {
              await RemoteConfigService.refreshInBackground();
            },
          );
        }

        if (needsForceUpdate) {
          return _RemoteGateScreen(
            icon: Icons.system_update_rounded,
            title: 'नया अपडेट आवश्यक है',
            message:
                'बेहतर सुरक्षा और नई सुविधाओं के लिए कृपया ऐप का नया संस्करण (${RemoteConfigService.minSupportedVersion}+) इंस्टॉल करें।',
            buttonText: 'अपडेट लिंक कॉपी करें',
            onAction: () async {
              await Clipboard.setData(
                ClipboardData(text: RemoteConfigService.updateUrl),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('अपडेट लिंक क्लिपबोर्ड पर कॉपी हो गया है।'),
                  ),
                );
              }
            },
          );
        }

        return child ?? const SizedBox.shrink();
      },
      home: const AppStartupGate(),
    );
  }
}

class _RemoteGateScreen extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String buttonText;
  final VoidCallback onAction;

  const _RemoteGateScreen({
    required this.icon,
    required this.title,
    required this.message,
    required this.buttonText,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF7),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14FF6A00),
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFF7ED),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: AppColors.brandOrange, size: 34),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textHeading,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textMuted,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed: onAction,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandOrange,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          buttonText,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppStartupGate extends StatefulWidget {
  const AppStartupGate({super.key});

  @override
  State<AppStartupGate> createState() => _AppStartupGateState();
}

class _AppStartupGateState extends State<AppStartupGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await NotificationService.initialize();
      await NotificationService.ensureTokenSynced();
    });
    _checkInitialAuth();
  }

  Future<void> _checkInitialAuth() async {
    final startupTrace = await AppFirebaseService.startTrace('app_startup_auth');
    try {
      await AppConfig.loadDynamicSettings();
      final token = await ApiClient.getToken();
      if (token == null || token.isEmpty) {
        await AppFirebaseService.stopTrace(
          startupTrace,
          attributes: {'outcome': 'logged_out'},
        );
        _navigate(const LoginScreen());
        return;
      }

      final response = await ApiClient.dio.get(
        '',
        queryParameters: {'action': ApiEndpoints.status},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      final data = response.data;
      if (data != null && data['success'] == true) {
        final provData = data['data'];
        if (provData is Map<String, dynamic>) {
          await ApiClient.saveProvider(provData);
        }
        final status = data['data']?['verification_status']?.toString();
        final isVerified =
            status == 'verified' || status == 'active' || status == 'approved';
        await AppFirebaseService.stopTrace(
          startupTrace,
          attributes: {
            'outcome': isVerified ? 'verified_dashboard' : 'pending_screen',
          },
        );
        if (isVerified) {
          _navigate(const DashboardScreen());
        } else {
          _navigate(
            PendingScreen(
              initialProviderData:
                  provData is Map<String, dynamic> ? provData : null,
            ),
          );
        }
        return;
      }

      final msg = data?['message']?.toString() ?? '';
      if (msg.contains('pending_verification')) {
        await AppFirebaseService.stopTrace(
          startupTrace,
          attributes: {'outcome': 'pending_message'},
        );
        _navigate(const PendingScreen());
        return;
      }

      await ApiClient.clearAuth();
      await AppFirebaseService.stopTrace(
        startupTrace,
        attributes: {'outcome': 'auth_cleared'},
      );
      _navigate(const LoginScreen());
    } catch (e, stack) {
      unawaited(
        AppFirebaseService.recordNonFatalError(
          e,
          stack,
          reason: 'startup_auth_check_failed',
        ),
      );
      await AppFirebaseService.stopTrace(
        startupTrace,
        attributes: {'outcome': 'error_fallback'},
      );
      _navigate(const PendingScreen());
    }
  }

  void _navigate(Widget screen) {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 44,
              height: 44,
              child: CircularProgressIndicator(
                color: AppColors.brandOrange,
                strokeWidth: 3,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              AppConfig.appName,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: AppColors.textHeading,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'सेवा साथी पोर्टल लोड हो रहा है...',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
