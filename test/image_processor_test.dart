import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:quick_answer/image_processor.dart';

void main() {
  test('resizes a landscape capture to 1280 upload and 320 thumbnail keeping aspect ratio', () {
    final source = img.Image(width: 2000, height: 1000);
    final result = processCapturedImage(Uint8List.fromList(img.encodeJpg(source, quality: 90)));
    final upload = img.decodeImage(result.upload)!;
    final thumbnail = img.decodeImage(result.thumbnail)!;
    expect(upload.width, 1280);
    expect(upload.height, 640);
    expect(thumbnail.width, 320);
    expect(thumbnail.height, 160);
  });

  test('keeps a small image at its original size', () {
    final source = img.Image(width: 100, height: 50);
    final result = processCapturedImage(Uint8List.fromList(img.encodeJpg(source)));
    final thumbnail = img.decodeImage(result.thumbnail)!;
    expect(thumbnail.width, 100);
    expect(thumbnail.height, 50);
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
    final upload = img.decodeImage(result.upload)!;
    final thumbnail = img.decodeImage(result.thumbnail)!;
    expect(upload.width, 270);
    expect(upload.height, 360);
    expect(thumbnail.width, 240);
    expect(thumbnail.height, 320);
  });

  test('throws FormatException for invalid image bytes', () {
    expect(() => processCapturedImage(Uint8List.fromList([1, 2, 3])), throwsFormatException);
  });
}
