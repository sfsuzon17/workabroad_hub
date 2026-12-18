import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

import '../core/app_config.dart';
import '../core/formatters.dart';

/// Languages offered for chat translation. The key is sent to the AI model;
/// the value is shown in the menu in that language.
const Map<String, String> kTranslationLanguages = {
  'English': 'English',
  'Korean': '한국어',
  'Vietnamese': 'Tiếng Việt',
  'Chinese (Simplified)': '中文',
  'Uzbek': "O'zbekcha",
  'Nepali': 'नेपाली',
  'Mongolian': 'Монгол',
  'Indonesian': 'Bahasa Indonesia',
  'Japanese': '日本語',
  'Russian': 'Русский',
  'Bengali': 'বাংলা',
};

/// AI translation for chat messages using Firebase AI Logic with the
/// Gemini Developer API. Works on the free Spark plan after AI Logic is
/// turned on in the Firebase console (see README).
class TranslationService {
  TranslationService._();
  static final TranslationService instance = TranslationService._();

  final Map<String, String> _cache = {};

  /// Index in [kTranslationModels] of the model that last worked.
  int _modelIndex = 0;

  GenerativeModel _gemini(int i) => FirebaseAI.googleAI().generativeModel(model: kTranslationModels[i]);

  /// True when the error means "this model can't be used" (retired, not
  /// offered to new projects, wrong name), so the next model should be tried.
  static bool _modelUnavailable(String msg) =>
      msg.contains('not found') ||
      msg.contains('404') ||
      msg.contains('is not supported') ||
      msg.contains('no longer available') ||
      msg.contains('not available to new') ||
      msg.contains('deprecated') ||
      msg.contains('unsupported model') ||
      msg.contains('model');  // most other model errors mention "model"

  String? cached(String text, String language) => _cache['$language|$text'];

  /// Translates [text] into [language] (an English language name such as
  /// "Korean"). Results are cached for this session.
  Future<String> translate(String text, String language) async {
    final source = text.trim();
    if (source.isEmpty) return source;
    final key = '$language|$source';
    final hit = _cache[key];
    if (hit != null) return hit;
    final prompt = 'You translate chat messages between international students and employers in South Korea.\n'
        'Translate the message below into $language. Keep the meaning, tone, names, numbers, dates and links. '
        'Reply with the translation only — no quotes, notes or explanations. '
        'If the message is already in $language, reply with it unchanged.\n\n'
        'Message:\n$source';
    Object? lastError;
    for (var i = _modelIndex; i < kTranslationModels.length; i++) {
      try {
        final response = await _gemini(i).generateContent([Content.text(prompt)]);
        final out = (response.text ?? '').trim();
        if (out.isEmpty) throw const AppException('Translation is not available right now. Please try again.');
        _modelIndex = i;
        _cache[key] = out;
        return out;
      } on AppException {
        rethrow;
      } catch (e) {
        // Shown in the browser console (F12 → Console) to help with setup.
        debugPrint('Translation failed with ${kTranslationModels[i]}: $e');
        lastError = e;
        final msg = e.toString().toLowerCase();
        final quota = msg.contains('quota') || msg.contains('429') || msg.contains('resource_exhausted');
        if (quota || !_modelUnavailable(msg)) break;
      }
    }
    final msg = lastError.toString().toLowerCase();
    if (msg.contains('quota') || msg.contains('429') || msg.contains('resource_exhausted')) {
      throw const AppException('Too many translations right now. Please wait a minute and try again.');
    }
    if (msg.contains('api') && (msg.contains('not been used') || msg.contains('disabled') || msg.contains('permission'))) {
      throw const AppException('AI translation is not turned on for this website yet.');
    }
    throw const AppException('Translation is not available right now. Please try again.');
  }
}