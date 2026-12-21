import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

/// Firebase configuration for Mehru (`mehru-c8794`).
class DefaultFirebaseOptions {
  static const bool isConfigured = true;

  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDDpiJxuzTcT2Pofuyx8sm4z19iIm5VK08',
    appId: '1:505268727052:android:7833f338367939e1632d29',
    messagingSenderId: '505268727052',
    projectId: 'mehru-c8794',
    storageBucket: 'mehru-c8794.firebasestorage.app',
  );
}
