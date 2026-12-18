/// Project-wide switches.
///
/// Firebase Storage needs the Blaze plan. While the project stays on the free
/// Spark plan this is `false`:
/// - profile photos and company logos are shrunk in the browser and saved
///   inside Firestore as small images (data URLs);
/// - résumé (PDF) upload is hidden, because PDFs are too large for Firestore.
///
/// After upgrading to Blaze and clicking "Get started" on the Storage page,
/// change `false` to `true` below and run `firebase deploy --only storage`.
bool get kStorageEnabled => false;

/// Public address of the website, used for shared job links when the app is
/// not running in a browser. On the web the current address is used instead.
const String kSiteUrl = 'https://workabroad-hub-e1fee.web.app';

/// Gemini models used for chat translation through Firebase AI Logic
/// (Gemini Developer API, free tier on the Spark plan). They are tried in
/// order: when Google retires a model or does not offer it to new projects,
/// the next one is used. Put a newer model first when one comes out.
const List<String> kTranslationModels = [
  'gemini-3.1-flash-lite',
  'gemini-3.5-flash-lite',
  'gemini-2.5-flash-lite',
];

/// reCAPTCHA (Fraud Defense) site key (public, safe to commit) for Firebase
/// App Check on the web. Firebase requires App Check for AI translation from
/// 21 January 2027. Leave empty to turn App Check off. See README → "App Check".
const String kRecaptchaSiteKey = '6LcA_D4uAAAAAOCMx59BdeUsM4RSpB9rzU7PZh0j';
