import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Bounded Gemini calls shared by agents. This service has no Firestore access.
class AgentAiService {
  static const _model = String.fromEnvironment(
    'MEHRU_GEMINI_MODEL',
    defaultValue: 'gemini-4-hydrogen',
  );
  static const _webSiteKey = String.fromEnvironment(
    'MEHRU_APP_CHECK_WEB_SITE_KEY',
  );
  static const _debugAppCheck = bool.fromEnvironment('MEHRU_APP_CHECK_DEBUG');

  static Future<void>? _activation;

  Future<void> _activate() async {
    if (kIsWeb && _webSiteKey.isEmpty) {
      throw StateError(
        'Gul needs the web App Check site key before it can connect.',
      );
    }
    try {
      await (_activation ??= FirebaseAppCheck.instance.activate(
        webProvider: kIsWeb ? ReCaptchaV3Provider(_webSiteKey) : null,
        androidProvider: kDebugMode && _debugAppCheck
            ? AndroidProvider.debug
            : AndroidProvider.playIntegrity,
      ));
    } catch (_) {
      _activation = null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> structured({
    required String instructions,
    required Map<String, dynamic> input,
    Uint8List? image,
    String? imageType,
  }) async {
    await _activate();
    final model = FirebaseAI.googleAI(appCheck: FirebaseAppCheck.instance)
        .generativeModel(
          model: _model,
          systemInstruction: Content.system(instructions),
          generationConfig: GenerationConfig(
            responseMimeType: 'application/json',
            maxOutputTokens: 1400,
            temperature: 0.25,
          ),
        );
    final response = await model
        .generateContent([
          Content.multi([
            TextPart(jsonEncode(input)),
            if (image != null && imageType != null)
              InlineDataPart(imageType, image),
          ]),
        ])
        .timeout(const Duration(seconds: 40));
    final decoded = jsonDecode(response.text ?? '');
    if (decoded is! Map<String, dynamic>)
      throw const FormatException('Unexpected styling response.');
    return decoded;
  }
}
