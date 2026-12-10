import 'package:flutter/material.dart';

/// Holds global navigation state so background/notification handlers can route safely.
class AppNavigation {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
}
