import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'image_processor.dart';

const EventChannel _accelerometerChannel = EventChannel(
  'quick_answer/accelerometer',
);

/// 根据重力加速度在屏幕平面上的分量计算元素旋转角（弧度，顺时针为正）。
double gravityRotationFromAcceleration(double x, double y) =>
    math.atan2(x, y);

/// 页面元素只取四个正交方向：竖直 0°、左横 +90°、倒置 180°、右横 -90°。
double snappedGravityRotation(double radians) {
  final degrees = radians * 180 / math.pi;
  return switch (captureImageRotationDegrees(degrees)) {
    90 => math.pi / 2,
    180 => math.pi,
    270 => -math.pi / 2,
    _ => 0,
  };
}

/// 取与当前角度最接近的等价角，避免 ±π 附近跳变。
double _shortestAngleDelta(double delta) {
  const fullTurn = math.pi * 2;
  return (delta + math.pi) % fullTurn - math.pi;
}

/// 共享的重力倾角：让多个元素跟随同一份平滑后的旋转角度。
class GravityRotation extends ValueNotifier<double> {
  GravityRotation({this.smoothing = 0.12}) : super(0);

  static const double _minHorizontalGravity = 2.0;

  final double smoothing;
  final ValueNotifier<double> snappedRotation = ValueNotifier<double>(0);
  StreamSubscription<List<double>>? _subscription;
  bool _hasSample = false;

  void start() {
    _subscription ??= _accelerometerChannel
        .receiveBroadcastStream()
        .map(
          (event) => (event as List)
              .take(2)
              .map((value) => (value as num).toDouble())
              .toList(),
        )
        .listen(
          (values) => addAcceleration(values[0], values[1]),
          onError: (Object _) {},
        );
  }

  @visibleForTesting
  void addAcceleration(double x, double y) {
    if (math.sqrt(x * x + y * y) < _minHorizontalGravity) return;
    final target = gravityRotationFromAcceleration(x, y);
    if (!_hasSample) {
      _hasSample = true;
      value = target;
      _syncSnapped();
      return;
    }
    final delta = _shortestAngleDelta(target - value);
    value = _shortestAngleDelta(value + delta * smoothing);
    _syncSnapped();
  }

  void _syncSnapped() {
    final next = snappedGravityRotation(value);
    if (next != snappedRotation.value) snappedRotation.value = next;
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    snappedRotation.dispose();
    super.dispose();
  }
}

/// 以自身中心跟随重力旋转到四个离散方向的子元素，切换时沿最短路径过渡。
class GravityAligned extends StatefulWidget {
  const GravityAligned({
    super.key,
    required this.rotation,
    required this.child,
  });

  final ValueListenable<double> rotation;
  final Widget child;

  @override
  State<GravityAligned> createState() => _GravityAlignedState();
}

class _GravityAlignedState extends State<GravityAligned>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late double _fromAngle;
  late double _toAngle;
  late double _snappedTarget;

  @override
  void initState() {
    super.initState();
    _snappedTarget = snappedGravityRotation(widget.rotation.value);
    _fromAngle = _snappedTarget;
    _toAngle = _snappedTarget;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1,
    );
    widget.rotation.addListener(_onRotationChanged);
  }

  @override
  void didUpdateWidget(covariant GravityAligned oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rotation == widget.rotation) return;
    oldWidget.rotation.removeListener(_onRotationChanged);
    widget.rotation.addListener(_onRotationChanged);
    _onRotationChanged();
  }

  double get _currentAngle {
    final t = Curves.easeOutCubic.transform(_controller.value);
    return _fromAngle + (_toAngle - _fromAngle) * t;
  }

  void _onRotationChanged() {
    final next = snappedGravityRotation(widget.rotation.value);
    if (next == _snappedTarget) return;
    _snappedTarget = next;
    final current = _currentAngle;
    final delta = _shortestAngleDelta(next - current);
    _fromAngle = current;
    _toAngle = current + delta;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    widget.rotation.removeListener(_onRotationChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) =>
          Transform.rotate(angle: _currentAngle, child: child),
    );
  }
}
