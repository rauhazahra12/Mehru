import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;

/// Firebase configuration for Mehru (`mehru-c8794`).
class DefaultFirebaseOptions {
  static const bool isConfigured = true;
  static const projectId = 'mehru-c8794';

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.linux:
      case TargetPlatform.windows:
      case TargetPlatform.macOS:
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'Firebase configuration is unavailable for this platform.',
        );
      case TargetPlatform.fuchsia:
        throw UnsupportedError(
          'Firebase configuration is unavailable for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDDpiJxuzTcT2Pofuyx8sm4z19iIm5VK08',
    appId: '1:505268727052:android:7833f338367939e1632d29',
    messagingSenderId: '505268727052',
    projectId: projectId,
    storageBucket: 'mehru-c8794.firebasestorage.app',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDBf3OJtuNOo2KNichq4qKZzyprpLoc7CQ',
    authDomain: 'mehru-c8794.firebaseapp.com',
    projectId: projectId,
    storageBucket: 'mehru-c8794.firebasestorage.app',
    messagingSenderId: '505268727052',
    appId: '1:505268727052:web:4be9d739b3b196d3632d29',
    measurementId: 'G-04DJP9DK76',
  );
}
