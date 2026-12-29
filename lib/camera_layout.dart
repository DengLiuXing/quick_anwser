import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const double kCameraCircleSize = 38;
const double kCameraRatioBarHeight = kCameraCircleSize + 10;
const double kCameraShutterSize = 88;
const double kCameraShutterBottomPadding = 44;
const double kCameraShutterZoneGap = 12;
const double kCameraHudHorizontalMargin = 16;
const double kCameraHudEdge = 8;
const double kCameraHudGap = 12;
const double kCameraViewfinderInset = 4;
const double kCameraFrameSizeFactor = 0.96;

/// 竖横姿态切换时非方形比例取倒数，方形比例保持不变。
double cameraReciprocalRatio(double ratio) =>
    (ratio - 1).abs() < 0.0001 ? 1 : 1 / ratio;

/// 逻辑比例换算为锁竖屏坐标系下的取景框宽高比，横持时取倒数保持屏幕区域不变。
double cameraScreenFrameRatio(double ratio, {required bool landscapeTilt}) =>
    landscapeTilt ? cameraReciprocalRatio(ratio) : ratio;

/// 取景器 HUD 规范容器：左右直达屏幕边缘，顶部接抽屉栏，底部停在快门区上方。
Rect cameraHudRegion({
  required Size screen,
  required double drawerPeek,
  required double bottomInset,
}) {
  final shutterTop =
      screen.height -
      bottomInset -
      kCameraShutterBottomPadding -
      kCameraShutterSize;
  final bottom = math.max(drawerPeek, shutterTop - kCameraShutterZoneGap);
  return Rect.fromLTRB(0, drawerPeek, screen.width, bottom);
}

Size _cameraFrameSize(Rect area, double ratio) {
  if (area.width <= 0 || area.height <= 0) return Size.zero;
  final width =
      math.min(area.width, area.height * ratio) * kCameraFrameSizeFactor;
  return Size(width, width / ratio);
}

Offset clampCameraFrameCenter({
  required Rect area,
  required Size frameSize,
  required Offset target,
}) {
  final halfW = frameSize.width / 2;
  final halfH = frameSize.height / 2;
  final cx = target.dx.clamp(area.left + halfW, area.right - halfW).toDouble();
  final cy = target.dy.clamp(area.top + halfH, area.bottom - halfH).toDouble();
  return Offset(cx, cy);
}

Rect cameraFrameRect({
  required Rect area,
  required double ratio,
  Offset? centerRatio,
}) {
  if (area.width <= 0 || area.height <= 0) return Rect.zero;
  final frameSize = _cameraFrameSize(area, ratio);
  if (frameSize.isEmpty) return Rect.zero;
  final target = centerRatio == null
      ? area.center
      : Offset(
          area.left + centerRatio.dx * area.width,
          area.top + centerRatio.dy * area.height,
        );
  final center = clampCameraFrameCenter(
    area: area,
    frameSize: frameSize,
    target: target,
  );
  return Rect.fromCenter(
    center: center,
    width: frameSize.width,
    height: frameSize.height,
  );
}
