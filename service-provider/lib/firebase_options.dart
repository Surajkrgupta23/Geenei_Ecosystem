// File generated for Geenei Service Provider Firebase configuration
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        return android;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAmeu-Y733kGjUTWEYfTqwjEV8CL0eLhoc',
    appId: '1:321163923160:web:4bface31044dac273551ad',
    messagingSenderId: '321163923160',
    projectId: 'geenei-service-provider',
    storageBucket: 'geenei-service-provider.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAmeu-Y733kGjUTWEYfTqwjEV8CL0eLhoc',
    appId: '1:321163923160:android:4bface31044dac273551ad',
    messagingSenderId: '321163923160',
    projectId: 'geenei-service-provider',
    storageBucket: 'geenei-service-provider.firebasestorage.app',
  );
}
