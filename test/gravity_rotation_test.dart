import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:quick_answer/camera_layout.dart';
import 'package:quick_answer/gravity_rotation.dart';

void main() {
  const deg = math.pi / 180;

  test('重力方向换算为与观察水平线一致的元素旋转角', () {
    expect(gravityRotationFromAcceleration(0, 9.8), closeTo(0, 1e-9));
    expect(gravityRotationFromAcceleration(-9.8, 0), closeTo(-90 * deg, 1e-9));
    expect(gravityRotationFromAcceleration(9.8, 0), closeTo(90 * deg, 1e-9));
  });

  test('首个采样直接对齐，后续采样平滑过渡', () {
    final rotation = GravityRotation(smoothing: 0.5);
    addTearDown(rotation.dispose);

    rotation.addAcceleration(-9.8, 0);
    expect(rotation.value, closeTo(-90 * deg, 1e-9));

    rotation.addAcceleration(0, 9.8);
    expect(rotation.value, closeTo(-45 * deg, 1e-9));
  });

  test('页面元素按重力区间吸附到四个正交方向', () {
    expect(snappedGravityRotation(0), 0);
    expect(snappedGravityRotation(30 * deg), 0);
    expect(snappedGravityRotation(60 * deg), closeTo(90 * deg, 1e-9));
    expect(snappedGravityRotation(150 * deg), closeTo(180 * deg, 1e-9));
    expect(snappedGravityRotation(-150 * deg), closeTo(180 * deg, 1e-9));
    expect(snappedGravityRotation(-60 * deg), closeTo(-90 * deg, 1e-9));
  });

  test('竖横切换时非方形比例取倒数，方形保持不变', () {
    expect(cameraReciprocalRatio(0.75), closeTo(4 / 3, 1e-9));
    expect(cameraReciprocalRatio(4 / 3), closeTo(0.75, 1e-9));
    expect(cameraReciprocalRatio(0.5625), closeTo(16 / 9, 1e-9));
    expect(cameraReciprocalRatio(16 / 9), closeTo(9 / 16, 1e-9));
    expect(cameraReciprocalRatio(1), 1);
  });

  test('横持时逻辑比例换算回同一块屏幕取景区域', () {
    expect(cameraScreenFrameRatio(0.75, landscapeTilt: false), 0.75);
    expect(
      cameraScreenFrameRatio(4 / 3, landscapeTilt: true),
      closeTo(0.75, 1e-9),
    );
    expect(
      cameraScreenFrameRatio(16 / 9, landscapeTilt: true),
      closeTo(9 / 16, 1e-9),
    );
    expect(cameraScreenFrameRatio(1, landscapeTilt: true), 1);
  });

  test('忽略接近水平放置时的微小投影，并正确处理 ±π 跨越', () {
    final filtered = GravityRotation();
    addTearDown(filtered.dispose);
    filtered.addAcceleration(0, 9.8);
    filtered.addAcceleration(0.2, 0.1);
    expect(filtered.value, closeTo(0, 1e-9));

    final wrapped = GravityRotation(smoothing: 1.0);
    addTearDown(wrapped.dispose);
    wrapped.addAcceleration(
      math.sin(170 * deg) * 9.8,
      math.cos(170 * deg) * 9.8,
    );
    expect(wrapped.value, closeTo(170 * deg, 1e-6));
    wrapped.addAcceleration(
      math.sin(-170 * deg) * 9.8,
      math.cos(-170 * deg) * 9.8,
    );
    expect(wrapped.value, closeTo(-170 * deg, 1e-6));
  });
}
