// Generated for project base-command-clone-is543 (Android app registered).
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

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

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCo4AKpnrlG4YRpBUO0iOUOpdZ_rlPLP7I',
    appId: '1:809527020913:android:2289b5613270a1a3eb7ad0',
    messagingSenderId: '809527020913',
    projectId: 'base-command-clone-is543',
    storageBucket: 'base-command-clone-is543.firebasestorage.app',
  );
}
