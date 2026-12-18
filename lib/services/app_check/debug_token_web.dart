import 'dart:js_interop';

@JS('FIREBASE_APPCHECK_DEBUG_TOKEN')
external set _debugToken(JSAny? value);

/// Makes the Firebase JS SDK print a debug token in the browser console
/// (look for "AppCheck debug token"). Add that token in Firebase Console →
/// App Check → Apps → ⋮ → Manage debug tokens so `flutter run -d chrome`
/// works on localhost.
void enableAppCheckDebugToken() => _debugToken = true.toJS;
