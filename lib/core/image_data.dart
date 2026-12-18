import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'formatters.dart';

/// Largest data URL we store in a Firestore field (about 300 KB of text).
/// Firestore documents are limited to 1 MB, and the photo/logo is also copied
/// onto applications and job listings.
const int kMaxImageDataUrlLength = 300 * 1024;

/// Shrinks an uploaded image so its longest side is at most [maxSide] pixels
/// and returns it as a `data:image/png;base64,...` URL.
///
/// Used instead of Firebase Storage while the project is on the free plan.
Future<String> encodeImageDataUrl(Uint8List bytes, {int maxSide = 160}) async {
  ui.Codec? codec;
  ui.Image? image;
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    codec = await ui.instantiateImageCodecWithSize(buffer, getTargetSize: (int width, int height) {
      final longest = width > height ? width : height;
      if (longest <= maxSide) return ui.TargetImageSize(width: width, height: height);
      final scale = maxSide / longest;
      return ui.TargetImageSize(
        width: (width * scale).round().clamp(1, maxSide).toInt(),
        height: (height * scale).round().clamp(1, maxSide).toInt(),
      );
    });
    final frame = await codec.getNextFrame();
    image = frame.image;
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw const AppException('This image could not be read. Try a JPG or PNG file.');
    final url = 'data:image/png;base64,${base64Encode(data.buffer.asUint8List())}';
    if (url.length > kMaxImageDataUrlLength) {
      throw const AppException('This image is too large. Please choose a smaller image.');
    }
    return url;
  } on AppException {
    rethrow;
  } catch (_) {
    throw const AppException('This image could not be read. Try a JPG or PNG file.');
  } finally {
    image?.dispose();
    codec?.dispose();
  }
}
