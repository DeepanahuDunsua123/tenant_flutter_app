import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:tenant_flutter_application/utils/image_compressor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('compressImageToFit shrinks a large photo under the size limit',
      () async {
    // Random noise compresses poorly: this JPEG is far over 350KB.
    final random = Random(42);
    final image = img.Image(width: 1600, height: 1200);
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        image.setPixelRgb(
          x,
          y,
          random.nextInt(256),
          random.nextInt(256),
          random.nextInt(256),
        );
      }
    }
    final bigBytes = img.encodeJpg(image, quality: 100);
    expect(bigBytes.length, greaterThan(350 * 1024));

    final dir = Directory.systemTemp.createTempSync('compress_test');
    final file = File('${dir.path}/photo.jpg');
    file.writeAsBytesSync(bigBytes);

    final resultPath = await compressImageToFit(file.path);

    expect(resultPath, isNot(file.path), reason: 'should write a new file');
    expect(
      File(resultPath).lengthSync(),
      lessThanOrEqualTo(350 * 1024),
      reason: 'compressed photo must fit the upload budget',
    );

    dir.deleteSync(recursive: true);
  });

  test('compressImageToFit keeps an already-small file untouched', () async {
    final image = img.Image(width: 64, height: 64);
    final bytes = img.encodeJpg(image, quality: 50);

    final dir = Directory.systemTemp.createTempSync('compress_test_small');
    final file = File('${dir.path}/small.jpg');
    file.writeAsBytesSync(bytes);

    final resultPath = await compressImageToFit(file.path);

    expect(resultPath, file.path, reason: 'no rewrite when already small');

    dir.deleteSync(recursive: true);
  });

  test('compressImageToFit falls back to the original path on bad data',
      () async {
    final dir = Directory.systemTemp.createTempSync('compress_test_bad');
    final file = File('${dir.path}/broken.jpg');
    file.writeAsBytesSync(List<int>.filled(400 * 1024, 7));

    final resultPath = await compressImageToFit(file.path);

    expect(resultPath, file.path, reason: 'undecodable data is never blocking');

    dir.deleteSync(recursive: true);
  });
}
