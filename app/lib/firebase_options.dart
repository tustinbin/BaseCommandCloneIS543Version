// Generated for project base-command-clone-is543 (Android app registered).
// API key lives in gitignored [firebase_secrets.dart] (see firebase_secrets.example.dart).
// Optional override: --dart-define=FIREBASE_ANDROID_API_KEY=...
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

import 'firebase_secrets.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web. '
        'Register a Web app in Firebase console if needed.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for iOS yet. '
          'Add an iOS app in Firebase when you move to Xcode.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  /// Prefer compile-time `--dart-define`; otherwise [firebaseAndroidApiKey]
  /// from gitignored `firebase_secrets.dart` (works with IDE Run + hot restart).
  static const String androidApiKey = String.fromEnvironment(
    'FIREBASE_ANDROID_API_KEY',
    defaultValue: firebaseAndroidApiKey,
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: androidApiKey,
    appId: '1:809527020913:android:2289b5613270a1a3eb7ad0',
    messagingSenderId: '809527020913',
    projectId: 'base-command-clone-is543',
    storageBucket: 'base-command-clone-is543.firebasestorage.app',
  );
}
