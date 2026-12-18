// Saves text as a downloaded file. On the web this triggers a browser
// download; elsewhere it returns false so the caller can fall back to the
// clipboard.
export 'download_stub.dart' if (dart.library.js_interop) 'download_web.dart';
