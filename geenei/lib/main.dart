import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/app_config.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (_) {}
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('customer_json');
  Map<String, dynamic>? customer;
  if (saved != null && saved.isNotEmpty) {
    customer = jsonDecode(saved) as Map<String, dynamic>;
  }
  runApp(GeeniApp(initialCustomer: customer));
}

class GeeniApp extends StatelessWidget {
  final Map<String, dynamic>? initialCustomer;
  const GeeniApp({super.key, this.initialCustomer});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Geenei - Book Services',
      debugShowCheckedModeBanner: false,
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
