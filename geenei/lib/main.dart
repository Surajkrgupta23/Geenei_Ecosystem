import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/app_config.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/firebase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppFirebaseService.initializeCore();
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('customer_json');
  Map<String, dynamic>? customer;
  if (saved != null && saved.isNotEmpty) {
    customer = jsonDecode(saved) as Map<String, dynamic>;
  }
  await AppConfig.loadDynamicSettings().timeout(
    const Duration(seconds: 3),
    onTimeout: () {},
  );
  runApp(GeeniApp(initialCustomer: customer));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(AppFirebaseService.initializeDeferred());
  });
}

class GeeniApp extends StatelessWidget {
  final Map<String, dynamic>? initialCustomer;
  const GeeniApp({super.key, this.initialCustomer});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Geenei - Book Services',
      debugShowCheckedModeBanner: false,
      navigatorObservers: AppFirebaseService.navigatorObservers,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppConfig.primaryColor,
          primary: AppConfig.primaryColor,
        ),
        scaffoldBackgroundColor: AppConfig.bgColor,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppConfig.primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: initialCustomer != null
          ? HomeScreen(customer: initialCustomer!)
          : const LoginScreen(),
    );
  }
}
