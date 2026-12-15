import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

class ProcessedImage {
  const ProcessedImage({required this.upload, required this.thumbnail});

  final Uint8List upload;
  final Uint8List thumbnail;
}

class CaptureCrop {
  const CaptureCrop({
    required this.screenWidth,
    required this.screenHeight,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final double screenWidth;
  final double screenHeight;
  final double left;
  final double top;
  final double width;
  final double height;
}

typedef CaptureTask = ({
  Uint8List bytes,
  double screenWidth,
  double screenHeight,
  double left,
  double top,
  double width,
  double height,
  bool crop,
});

ProcessedImage processCaptureTask(CaptureTask task) {
  return processCapturedImage(
    task.bytes,
    crop: task.crop
        ? CaptureCrop(
            screenWidth: task.screenWidth,
            screenHeight: task.screenHeight,
            left: task.left,
            top: task.top,
            width: task.width,
            height: task.height,
          )
        : null,
  );
}

ProcessedImage processCapturedImage(Uint8List captured, {CaptureCrop? crop}) {
  final decoded = img.decodeImage(captured);
  if (decoded == null) throw const FormatException('无法解码这张照片');
  final oriented = img.bakeOrientation(decoded);
  final source = crop == null ? oriented : _cropToViewport(oriented, crop);
  return ProcessedImage(
    upload: _encodeWithin(source, 1280, 85),
    thumbnail: _encodeWithin(source, 320, 72),
  );
}

img.Image _cropToViewport(img.Image source, CaptureCrop crop) {
  if (crop.width <= 0 ||
      crop.height <= 0 ||
      crop.screenWidth <= 0 ||
      crop.screenHeight <= 0) {
    return source;
  }
  final scale = math.max(
    crop.screenWidth / source.width,
    crop.screenHeight / source.height,
  );
  final offsetX = (crop.screenWidth - source.width * scale) / 2;
  final offsetY = (crop.screenHeight - source.height * scale) / 2;
  final left =
      ((crop.left - offsetX) / scale).floor().clamp(0, source.width - 1).toInt();
  final top =
      ((crop.top - offsetY) / scale).floor().clamp(0, source.height - 1).toInt();
  final right = ((crop.left + crop.width - offsetX) / scale)
      .ceil()
      .clamp(left + 1, source.width)
      .toInt();
  final bottom = ((crop.top + crop.height - offsetY) / scale)
      .ceil()
      .clamp(top + 1, source.height)
      .toInt();
  return img.copyCrop(
    source,
    x: left,
    y: top,
    width: right - left,
    height: bottom - top,
  );
}

Uint8List _encodeWithin(img.Image source, int maxSide, int quality) {
  final portrait = source.height >= source.width;
  final longSide = portrait ? source.height : source.width;
  final output = longSide <= maxSide
      ? source
      : portrait
          ? img.copyResize(source, height: maxSide, interpolation: img.Interpolation.linear)
          : img.copyResize(source, width: maxSide, interpolation: img.Interpolation.linear);
  return img.encodeJpg(output, quality: quality);
}
