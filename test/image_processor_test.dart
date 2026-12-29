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

  test('rotates cropped result upright according to gravity angle', () {
    final source = img.Image(width: 1200, height: 900);
    img.fill(source, color: img.ColorRgb8(30, 90, 150));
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
      counterClockwiseRotationDegrees: 90,
    );
    final image = img.decodeImage(result)!;
    expect(image.width, 360);
    expect(image.height, 270);
  });

  test('classifies gravity angles into portrait and three sideways ranges', () {
    expect(captureImageRotationDegrees(0), 0);
    expect(captureImageRotationDegrees(-44.9), 0);
    expect(captureImageRotationDegrees(44.9), 0);
    expect(captureImageRotationDegrees(45), 90);
    expect(captureImageRotationDegrees(90), 90);
    expect(captureImageRotationDegrees(134.9), 90);
    expect(captureImageRotationDegrees(135), 180);
    expect(captureImageRotationDegrees(180), 180);
    expect(captureImageRotationDegrees(-179), 180);
    expect(captureImageRotationDegrees(-135), 270);
    expect(captureImageRotationDegrees(-90), 270);
    expect(captureImageRotationDegrees(-45), 0);
    expect(captureIsLandscapeTilt(0), isFalse);
    expect(captureIsLandscapeTilt(90), isTrue);
    expect(captureIsLandscapeTilt(180), isFalse);
    expect(captureIsLandscapeTilt(-90), isTrue);
    expect(captureIsLandscapeTilt(-180), isFalse);
  });

  test('left-side-down rotates the image counterclockwise by 90 degrees', () {
    final source = img.Image(width: 100, height: 200);
    img.fill(source, color: img.ColorRgb8(220, 30, 30));
    img.fillRect(
      source,
      x1: 0,
      y1: 100,
      x2: 99,
      y2: 199,
      color: img.ColorRgb8(30, 30, 220),
    );
    final result = processCapturedImage(
      Uint8List.fromList(img.encodeJpg(source)),
      counterClockwiseRotationDegrees: 90,
    );
    final image = img.decodeImage(result)!;
    expect(image.width, 200);
    expect(image.height, 100);
    final left = image.getPixel(30, 50);
    final right = image.getPixel(170, 50);
    expect(left.r, greaterThan(150));
    expect(left.b, lessThan(100));
    expect(right.b, greaterThan(150));
    expect(right.r, lessThan(100));
  });

  test('throws FormatException for invalid image bytes', () {
    expect(() => processCapturedImage(Uint8List.fromList([1, 2, 3])), throwsFormatException);
  });
}
