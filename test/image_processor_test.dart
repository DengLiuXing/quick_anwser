import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:quick_answer/image_processor.dart';

void main() {
  test('resizes a landscape capture to a 1280px JPEG keeping aspect ratio', () {
    final source = img.Image(width: 2000, height: 1000);
    final result = processCapturedImage(Uint8List.fromList(img.encodeJpg(source, quality: 90)));
    final image = img.decodeImage(result)!;
    expect(image.width, 1280);
    expect(image.height, 640);
  });

  test('keeps a small image at its original size', () {
    final source = img.Image(width: 100, height: 50);
    final result = processCapturedImage(Uint8List.fromList(img.encodeJpg(source)));
    final image = img.decodeImage(result)!;
    expect(image.width, 100);
    expect(image.height, 50);
  });

  test('crops the captured image to the 3:4 viewfinder rect before resizing', () {
    final source = img.Image(width: 1200, height: 900);
    img.fill(source, color: img.ColorRgb8(255, 0, 0));
    final result = processCapturedImage(
      Uint8List.fromList(img.encodeJpg(source)),
      crop: const CaptureCrop(
        screenWidth: 600,
        screenHeight: 1000,
        left: 100,
        top: 200,
        width: 300,
        height: 400,
      ),
    );
    final image = img.decodeImage(result)!;
    expect(image.width, 270);
    expect(image.height, 360);
  });

  test('throws FormatException for invalid image bytes', () {
    expect(() => processCapturedImage(Uint8List.fromList([1, 2, 3])), throwsFormatException);
  });
}
