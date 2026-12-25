import 'dart:convert' show jsonDecode, jsonEncode;
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Bounded Gemini calls shared by agents. This service has no Firestore access.
class AgentAiService {
  static const _model = String.fromEnvironment(
    'MEHRU_GEMINI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );
  static const _webSiteKey = String.fromEnvironment(
    'MEHRU_APP_CHECK_WEB_SITE_KEY',
    defaultValue: '6LdrW08uAAAAAPKnRhdUAvoeWglk3adnx79quyL9',
  );
  static const _debugAppCheck = bool.fromEnvironment('MEHRU_APP_CHECK_DEBUG');

  static Future<void>? _activation;

  Future<void> _activate() async {
    if (kIsWeb && _webSiteKey.isEmpty) {
      throw StateError('Mehru AI is unavailable on this build.');
    }
    try {
      await (_activation ??= FirebaseAppCheck.instance.activate(
        webProvider: kIsWeb ? ReCaptchaEnterpriseProvider(_webSiteKey) : null,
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
    Uint8List? secondImage,
    String? secondImageType,
  }) async {
    try {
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
              if (secondImage != null && secondImageType != null)
                InlineDataPart(secondImageType, secondImage),
            ]),
          ])
          .timeout(const Duration(seconds: 40));
      final decoded = jsonDecode(response.text ?? '');
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Unexpected assistant response.');
      }
      return decoded;
    } catch (error) {
      final issue = error.toString().toLowerCase();
      if (issue.contains('genai config not found')) {
        throw StateError(
          'Gemini setup is incomplete. Finish enabling the Gemini Developer API in Firebase AI Logic.',
        );
      }
      if (issue.contains('app check') ||
          issue.contains('appcheck/') ||
          issue.contains('recaptcha-error')) {
        throw StateError(
          'Firebase could not verify this app for Gemini. Open Mehru on its configured web address and try again.',
        );
      }
      rethrow;
    }
  }
}
