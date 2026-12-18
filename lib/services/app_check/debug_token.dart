// Turns on the App Check debug token in the browser (local testing only).
// Elsewhere it does nothing.
export 'debug_token_stub.dart' if (dart.library.js_interop) 'debug_token_web.dart';
