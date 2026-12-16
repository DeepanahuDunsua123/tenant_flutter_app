import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Compresses a picked photo so it fits within [maxBytes].
///
/// The tenant API rejects request bodies larger than ~1-1.5MB (the server
/// closes the connection mid-upload, which surfaced as
/// "Upload failed. Please check your internet connection"). Both profile
/// verification photos travel in ONE multipart request, so each one is
/// capped at ~350KB to keep the total request safely below the limit.
///
/// Returns:
///  - the original [path] when it is already small enough (or when the
///    image cannot be decoded - the server then validates it instead), or
///  - the path of a newly written `<name>_c.jpg` next to the original.
Future<String> compressImageToFit(
  String path, {
  int maxBytes = 350 * 1024,
}) async {
  try {
    final file = File(path);
    final original = await file.readAsBytes();
    if (original.length <= maxBytes) return path;

    var image = img.decodeImage(original);
    if (image == null) return path;

    // Very large photos are downscaled first (keeps them readable while
    // making the JPEG much smaller).
    const maxSide = 1400;
    if (image.width > maxSide || image.height > maxSide) {
      image = image.width >= image.height
          ? img.copyResize(image, width: maxSide)
          : img.copyResize(image, height: maxSide);
    }

    Uint8List? encoded;
    for (final quality in [80, 65, 50, 40, 30, 20]) {
      encoded = img.encodeJpg(image, quality: quality);
      if (encoded.lengthInBytes <= maxBytes) break;
      encoded = null;
    }

    // Even the lowest quality was too big: downscale once more.
    if (encoded == null) {
      final smaller = img.copyResize(
        image,
        width: (image.width * 0.6).round(),
        height: (image.height * 0.6).round(),
      );
      encoded = img.encodeJpg(smaller, quality: 30);
    }

    final target = File('${file.path}_c.jpg');
    await target.writeAsBytes(encoded, flush: true);
    return target.path;
  } catch (_) {
    // Never break verification because of compression - send the original.
    return path;
  }
}
