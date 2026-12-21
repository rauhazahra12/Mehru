import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'app.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  var firebaseReady = false;
  try {
    if (DefaultFirebaseOptions.isConfigured) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      firebaseReady = true;
    } else {
      // Falls back to native google-services.json if present.
      await Firebase.initializeApp();
      firebaseReady = true;
    }
  } catch (e) {
    debugPrint('Firebase initialization deferred: $e');
    firebaseReady = false;
  }

  runApp(MehruApp(firebaseReady: firebaseReady));
}
