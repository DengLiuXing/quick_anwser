import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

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
  int counterClockwiseRotationDegrees,
  bool crop,
});

/// 根据重力角（拍摄页元素旋转角，顺时针为正）判定拍摄图像需要逆时针旋转的角度。
///
/// 返回 0 / 90 / 180 / 270：
/// - [-45°, 45°)：正常竖直，不旋转；
/// - [45°, 135°)：左侧边朝下，逆时针 90°；
/// - [135°, 180°] 或 [-180°, -135°)：倒置，旋转 180°；
/// - [-135°, -45°)：右侧边朝下，逆时针 270°（即顺时针 90°）。
int captureImageRotationDegrees(double gravityDegrees) {
  final normalized =
      ((gravityDegrees + 180) % 360 + 360) % 360 - 180;
  if (normalized >= -45 && normalized < 45) return 0;
  if (normalized >= 45 && normalized < 135) return 90;
  if (normalized >= -135 && normalized < -45) return 270;
  return 180;
}

/// 当前重力角是否处于横持区间（左侧边朝下或右侧边朝下）。
bool captureIsLandscapeTilt(double gravityDegrees) {
  final rotation = captureImageRotationDegrees(gravityDegrees);
  return rotation == 90 || rotation == 270;
}

Uint8List processCaptureTask(CaptureTask task) {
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
    counterClockwiseRotationDegrees: task.counterClockwiseRotationDegrees,
  );
}

Uint8List processCapturedImage(
  Uint8List captured, {
  CaptureCrop? crop,
  int counterClockwiseRotationDegrees = 0,
}) {
  final decoded = img.decodeImage(captured);
  if (decoded == null) throw const FormatException('无法解码这张照片');
  final oriented = img.bakeOrientation(decoded);
  final source = crop == null ? oriented : _cropToViewport(oriented, crop);
  final degrees =
      ((counterClockwiseRotationDegrees % 360) + 360) % 360;
  final upright = degrees == 0
      ? source
      : img.copyRotate(source, angle: -degrees);
  return _encodeWithin(upright, 1280, 85);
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
