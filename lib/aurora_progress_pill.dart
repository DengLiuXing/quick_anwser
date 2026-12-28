import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 进度胶囊：pending 时在胶囊外圈显示旋转极光，内部只保留 N/M 数字。
class AuroraProgressPill extends StatefulWidget {
  const AuroraProgressPill({
    super.key,
    required this.doneCount,
    required this.total,
    required this.pending,
    this.keyPrefix = 'camera-',
  });

  final int doneCount;
  final int total;
  final bool pending;
  final String keyPrefix;

  @override
  State<AuroraProgressPill> createState() => _AuroraProgressPillState();
}

class _AuroraProgressPillState extends State<AuroraProgressPill>
    with SingleTickerProviderStateMixin {
  AnimationController? _auroraController;

  @override
  void initState() {
    super.initState();
    if (widget.pending) _startAurora();
  }

  @override
  void didUpdateWidget(AuroraProgressPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pending == oldWidget.pending) return;
    if (widget.pending) {
      _startAurora();
    } else {
      _auroraController?.dispose();
      _auroraController = null;
    }
  }

  @override
  void dispose() {
    _auroraController?.dispose();
    super.dispose();
  }

  void _startAurora() {
    _auroraController ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final inlineStyle = theme.textTheme.labelMedium?.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w700,
    );
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${widget.doneCount}',
          key: ValueKey('${widget.keyPrefix}progress-done'),
          style: inlineStyle,
        ),
        Text('/', style: inlineStyle),
        Text(
          '${widget.total}',
          key: ValueKey('${widget.keyPrefix}progress-total'),
          style: inlineStyle,
        ),
      ],
    );
    final capsule = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: content,
    );
    final controller = _auroraController;
    final decorated = widget.pending && controller != null
        ? AnimatedBuilder(
            animation: controller,
            child: capsule,
            builder: (context, child) => CustomPaint(
              key: ValueKey('${widget.keyPrefix}progress-aurora'),
              painter: _AuroraRingPainter(phase: controller.value),
              child: child,
            ),
          )
        : capsule;

    return Semantics(
      label: '${widget.doneCount}/${widget.total}',
      child: SizedBox(
        width: 76,
        child: Center(
          child: Padding(padding: const EdgeInsets.all(3), child: decorated),
        ),
      ),
    );
  }
}

class _AuroraRingPainter extends CustomPainter {
  const _AuroraRingPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(1, 1, size.width - 2, size.height - 2);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(999));
    final start = phase * math.pi * 2;
    final gradient = SweepGradient(
      startAngle: start,
      endAngle: start + math.pi * 2,
      tileMode: TileMode.repeated,
      center: Alignment.center,
      colors: [
        const Color(0xFF7BF3E0).withValues(alpha: 0.06),
        const Color(0xFF7BF3E0).withValues(alpha: 0.06),
        const Color(0xFF7BF3E0).withValues(alpha: 0.85),
        const Color(0xFF6BE8FF).withValues(alpha: 1),
        const Color(0xFF8FA8FF).withValues(alpha: 0.95),
        const Color(0xFFD08CFF).withValues(alpha: 0.7),
        const Color(0xFF7BF3E0).withValues(alpha: 0.06),
      ],
      stops: const [0, 0.42, 0.54, 0.61, 0.68, 0.75, 1],
    );
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFF7BF3E0).withValues(alpha: 0.12);
    canvas.drawRRect(rrect, base);
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..shader = gradient.createShader(rect)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawRRect(rrect, glow);
    final crisp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..shader = gradient.createShader(rect);
    canvas.drawRRect(rrect, crisp);
  }

  @override
  bool shouldRepaint(covariant _AuroraRingPainter oldDelegate) =>
      oldDelegate.phase != phase;
}
