import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

import '../../core/app_config.dart';
import 'debug_token.dart';

/// Starts Firebase App Check on the web so that AI translation keeps working
/// once Firebase enforces App Check for AI Logic (from 21 January 2027).
///
/// Uses the Fraud Defense (reCAPTCHA Enterprise) provider: free up to
/// 10,000 checks a month, no credit card. Does nothing until
/// [kRecaptchaSiteKey] is set, and never stops the app from starting if
/// App Check fails.
Future<void> startAppCheck() async {
  if (!kIsWeb || kRecaptchaSiteKey.isEmpty) return;
  try {
    if (kDebugMode) enableAppCheckDebugToken();
    await FirebaseAppCheck.instance.activate(
      providerWeb: ReCaptchaEnterpriseProvider(kRecaptchaSiteKey),
    );
    await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(true);
  } catch (e) {
    debugPrint('App Check could not start: $e');
  }
}
