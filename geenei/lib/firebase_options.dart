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

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAmeu-Y733kGjUTWEYfTqwjEV8CL0eLhoc',
    appId: '1:321163923160:android:1efe53c93a1417283551ad',
    messagingSenderId: '321163923160',
    projectId: 'geenei-service-provider',
    storageBucket: 'geenei-service-provider.firebasestorage.app',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAmeu-Y733kGjUTWEYfTqwjEV8CL0eLhoc',
    appId: '1:321163923160:android:1efe53c93a1417283551ad',
    messagingSenderId: '321163923160',
    projectId: 'geenei-service-provider',
    authDomain: 'geenei-service-provider.firebaseapp.com',
    storageBucket: 'geenei-service-provider.firebasestorage.app',
  );
}
