import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../channels.dart';
import '../format.dart';
import '../image_processor.dart';
import '../models.dart';
import '../session_store.dart';
import '../settings.dart';
import '../theme.dart';
import '../vision_service.dart';
import '../widgets.dart';

class CameraPage extends StatefulWidget {
  const CameraPage({
    super.key,
    required this.session,
    required this.store,
    required this.channels,
    required this.vision,
    this.settings,
  });

  final Session session;
  final SessionStore store;
  final ChannelStore channels;
  final VisionService vision;
  final SettingsStore? settings;

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _drawerController;
  late final PageController _pageController;
  Future<void> _processingChain = Future<void>.value();
  CameraController? _controller;
  String? _cameraError;
  bool _startingCamera = false;
  bool _takingPicture = false;
  bool _dragStartedOpen = false;
  int _pageIndex = 0;
  Rect? _cropRect;
  Size _cropScreenSize = Size.zero;
  double _frameRatio = 0.75;
  Offset? _frameCenter;
  Rect? _currentFrameRect;
  Rect? _frameArea;

  static const List<({String label, double value})> _ratioPresets = [
    (label: '3:4', value: 0.75),
    (label: '4:3', value: 1.3333333333333333),
    (label: '1:1', value: 1.0),
    (label: '9:16', value: 0.5625),
    (label: '16:9', value: 1.7777777777777777),
  ];

  static const double _frameEdgeGap = 4;
  static const double _frameSizeBoost = 1.15;

  bool get _isResumed {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _drawerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..addStatusListener(_onDrawerStatusChanged);
    _pageController = PageController();
    unawaited(_initCamera());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _drawerController.removeStatusListener(_onDrawerStatusChanged);
    _drawerController.dispose();
    _pageController.dispose();
    final controller = _controller;
    _controller = null;
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  Future<void> _initCamera() async {
    if (_startingCamera || _controller != null) return;
    _startingCamera = true;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('no_camera', '没有找到可用的摄像头');
      }
      final description = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        description,
        ResolutionPreset.veryHigh,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted || !_isResumed) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _cameraError = null;
      });
    } catch (error) {
      if (mounted) setState(() => _cameraError = _describeCameraError(error));
    } finally {
      _startingCamera = false;
      if (mounted && _controller == null && _cameraError == null && _isResumed) {
        unawaited(_initCamera());
      }
    }
  }

  String _describeCameraError(Object error) {
    if (error is CameraException) {
      switch (error.code) {
        case 'CameraAccessDenied':
        case 'CameraAccessDeniedWithoutPrompt':
        case 'CameraAccessRestricted':
          return '没有相机权限，请在系统设置中允许「拍立答」使用相机。';
        case 'no_camera':
          return '没有找到可用的摄像头。';
      }
      return error.description ?? '相机初始化失败（${error.code}）。';
    }
    return '相机初始化失败，请重试。';
  }

  void _retryCamera() {
    if (_startingCamera) return;
    final old = _controller;
    _controller = null;
    if (old != null) unawaited(old.dispose());
    setState(() => _cameraError = null);
    unawaited(_initCamera());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      final controller = _controller;
      _controller = null;
      if (controller != null) {
        unawaited(controller.dispose());
        if (mounted) setState(() {});
      }
    } else if (state == AppLifecycleState.resumed) {
      if (mounted && _controller == null && _cameraError == null) {
        unawaited(_initCamera());
      }
    }
  }

  void _onDrawerStatusChanged(AnimationStatus status) {
    if (mounted) setState(() {});
  }

  void _revealAt(int index) {
    if (!mounted) return;
    final shots = widget.session.shots;
    if (index < 0 || index >= shots.length) return;
    _pageIndex = index;
    if (_pageController.hasClients) _pageController.jumpToPage(index);
  }

  void _goToPage(int target) {
    final shots = widget.session.shots;
    if (!mounted || !_pageController.hasClients || target < 0 || target >= shots.length) {
      return;
    }
    _pageIndex = target;
    unawaited(_pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    ));
  }

  void _openDrawerAt(int index) {
    if (_drawerController.value > 0.001) return;
    if (_pageController.hasClients) {
      _revealAt(index);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealAt(index));
    }
    unawaited(_drawerController.forward());
  }

  void _openLatest() {
    final shots = widget.session.shots;
    if (shots.isEmpty) return;
    final last = shots.length - 1;
    if (_pageController.hasClients) {
      _revealAt(last);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealAt(last));
    }
    unawaited(_drawerController.forward());
  }

  void _toggleDrawer() {
    if (_drawerController.value > 0.5) {
      unawaited(_drawerController.reverse());
    } else {
      _openLatest();
    }
  }

  void _handleDragStart() {
    _dragStartedOpen = _drawerController.value > 0.5;
  }

  void _handleDragUpdate(DragUpdateDetails details, double dragRange) {
    if (widget.session.shots.isEmpty) return;
    final delta = (details.primaryDelta ?? 0) / dragRange;
    _drawerController.value = (_drawerController.value + delta).clamp(0.0, 1.0);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (widget.session.shots.isEmpty) {
      unawaited(_drawerController.reverse());
      return;
    }
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -250) {
      unawaited(_drawerController.reverse());
    } else if (velocity > 250 || _drawerController.value >= 0.35) {
      if (_dragStartedOpen) {
        unawaited(_drawerController.forward());
      } else {
        _openLatest();
      }
    } else {
      unawaited(_drawerController.reverse());
    }
  }

  bool get _autoOpenDrawer => widget.settings?.autoOpenDrawer ?? true;

  void _scheduleAutoReveal(String shotId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final shots = widget.session.shots;
      final index = shots.indexWhere((shot) => shot.id == shotId);
      if (index < 0) return;
      _openDrawerAt(index);
    });
  }

  Future<void> _capture() async {
    if (_takingPicture) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (!_drawerController.isDismissed) {
      unawaited(_drawerController.reverse());
    }
    setState(() => _takingPicture = true);
    final session = widget.session;
    final store = widget.store;
    final vision = widget.vision;
    final cropRect = _cropRect;
    final cropScreenSize = _cropScreenSize;
    Uint8List? raw;
    try {
      final file = await controller.takePicture();
      raw = await file.readAsBytes();
      try {
        await File(file.path).delete();
      } catch (_) {}
    } catch (_) {
      _showMessage('拍照失败，请重试');
    } finally {
      if (mounted) setState(() => _takingPicture = false);
    }
    final bytes = raw;
    if (bytes == null) return;
    _processingChain = _processingChain.then(
      (_) => _processCaptured(
        bytes,
        session,
        store,
        vision,
        cropRect,
        cropScreenSize,
      ),
    );
  }

  Future<void> _processCaptured(
    Uint8List raw,
    Session session,
    SessionStore store,
    VisionService vision,
    Rect? cropRect,
    Size cropScreenSize,
  ) async {
    try {
      final task = (
        bytes: raw,
        screenWidth: cropScreenSize.width,
        screenHeight: cropScreenSize.height,
        left: cropRect?.left ?? 0,
        top: cropRect?.top ?? 0,
        width: cropRect?.width ?? 0,
        height: cropRect?.height ?? 0,
        crop: cropRect != null && !cropScreenSize.isEmpty,
      );
      final image = await compute<CaptureTask, Uint8List>(
        processCaptureTask,
        task,
      );
      final shot = await store.addShot(session, image: image);
      if (_autoOpenDrawer) _scheduleAutoReveal(shot.id);
      await vision.enqueue(
        session: session,
        shot: shot,
        prompt: session.prompt,
        imageBytes: image,
      );
    } on FormatException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('照片处理失败，请重试');
    }
  }

  Future<void> _copyAnswer(String answer) async {
    await Clipboard.setData(ClipboardData(text: answer));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制'), duration: Duration(seconds: 2)),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
  }

  Rect _frameRect(
    Size screen,
    double safeTop,
    double safeBottom,
    Offset? center,
  ) {
    final area = Rect.fromLTRB(
      _frameEdgeGap,
      _frameEdgeGap,
      screen.width - _frameEdgeGap,
      screen.height - _frameEdgeGap,
    );
    final reference = Rect.fromLTRB(16, safeTop, screen.width - 16, safeBottom);
    final legacyWidth = math.min(
      reference.width * 0.86,
      reference.height * _frameRatio,
    );
    final width = math.min(
      legacyWidth * _frameSizeBoost,
      math.min(area.width, area.height * _frameRatio),
    );
    final height = width / _frameRatio;
    final target = center ?? Offset(screen.width / 2, reference.center.dy);
    final halfW = width / 2;
    final halfH = height / 2;
    final cx = target.dx.clamp(area.left + halfW, area.right - halfW).toDouble();
    final cy = target.dy.clamp(area.top + halfH, area.bottom - halfH).toDouble();
    _frameArea = area;
    final rect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: width,
      height: height,
    );
    _currentFrameRect = rect;
    return rect;
  }

  void _moveFrame(Offset delta) {
    final rect = _currentFrameRect;
    final area = _frameArea;
    if (rect == null || area == null) return;
    final halfW = rect.width / 2;
    final halfH = rect.height / 2;
    final next = rect.center + delta;
    final cx = next.dx.clamp(area.left + halfW, area.right - halfW).toDouble();
    final cy = next.dy.clamp(area.top + halfH, area.bottom - halfH).toDouble();
    setState(() => _frameCenter = Offset(cx, cy));
  }

  void _selectRatio(double ratio) {
    if (ratio == _frameRatio) return;
    setState(() => _frameRatio = ratio);
  }

  Widget _buildRatioBar(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < _ratioPresets.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                _RatioChip(
                  label: _ratioPresets[i].label,
                  selected: (_ratioPresets[i].value - _frameRatio).abs() < 0.0001,
                  onTap: () => _selectRatio(_ratioPresets[i].value),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: PopScope(
        canPop: _drawerController.isDismissed,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && !_drawerController.isDismissed) {
            unawaited(_drawerController.reverse());
          }
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: ListenableBuilder(
            listenable: widget.store,
            builder: (context, _) {
              final media = MediaQuery.of(context);
              final shots = widget.session.shots;
              final ready = _controller?.value.isInitialized ?? false;
              return LayoutBuilder(
                builder: (context, constraints) {
                  final topInset = media.padding.top;
                  final bottomReserved = 158 + media.padding.bottom;
                  final drawerHeight = constraints.maxHeight;
                  final peek = math.min(
                    math.max(topInset + 40, constraints.maxHeight * 0.05),
                    drawerHeight,
                  );
                  final frame = _frameRect(
                    constraints.biggest,
                    topInset + 44,
                    constraints.maxHeight - bottomReserved - 56,
                    _frameCenter,
                  );
                  _cropRect = frame;
                  _cropScreenSize = constraints.biggest;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildPreview(),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 240,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.62),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (ready) ...[
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _ViewfinderPainter(rect: frame),
                            ),
                          ),
                        ),
                        Positioned.fromRect(
                          rect: frame,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanUpdate: (details) => _moveFrame(details.delta),
                            child: const SizedBox.expand(),
                          ),
                        ),
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: bottomReserved + 8,
                          child: _buildRatioBar(context),
                        ),
                      ],
                      Positioned(
                        top: peek,
                        left: 0,
                        right: 0,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: _buildTopBar(context),
                        ),
                      ),
                      if (ready)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: SafeArea(
                            top: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                              child: _buildShutter(),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: AnimatedBuilder(
                          animation: _drawerController,
                          builder: (context, child) {
                            final hidden = drawerHeight - peek;
                            return Transform.translate(
                              offset: Offset(
                                0,
                                -(1 - _drawerController.value) * hidden,
                              ),
                              child: child,
                            );
                          },
                          child: SizedBox(
                            height: drawerHeight,
                            child: _buildDrawer(
                              context,
                              shots,
                              drawerHeight,
                              peek,
                              topInset,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: media.padding.bottom + 56,
                        child: AnimatedBuilder(
                          animation: _drawerController,
                          builder: (context, child) {
                            final value = _drawerController.value;
                            final opacity = ((value - 0.5) / 0.5).clamp(0.0, 1.0);
                            if (opacity <= 0) return const SizedBox.shrink();
                            return Opacity(
                              opacity: opacity,
                              child: IgnorePointer(
                                ignoring: value < 0.95,
                                child: child,
                              ),
                            );
                          },
                          child: Center(
                            child: _ContinueCaptureButton(
                              onTap: () => unawaited(_drawerController.reverse()),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPreview() {
    final error = _cameraError;
    if (error != null) {
      return _CameraErrorView(message: error, onRetry: _retryCamera);
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const _CameraLoading();
    }
    final previewAspect = 1 / controller.value.aspectRatio;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: 1000,
          height: 1000 / previewAspect,
          child: CameraPreview(controller),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final session = widget.session;
    return Row(
      children: [
        _OverlayIconButton(
          icon: Icons.arrow_back_rounded,
          tooltip: '返回',
          onTap: () => Navigator.of(context).maybePop(),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline_rounded, size: 14, color: Colors.white),
              const SizedBox(width: 5),
              Text(
                '${session.promptName}任务 · 提示词已锁定',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildShutter() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: '拍照',
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => unawaited(_capture()),
              customBorder: const CircleBorder(),
              splashColor: Colors.white24,
              highlightColor: Colors.white10,
              child: SizedBox(
                width: 88,
                height: 88,
                child: Center(
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 4),
                    ),
                    padding: const EdgeInsets.all(7),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _takingPicture ? Colors.white70 : Colors.white,
                      ),
                      child: _takingPicture
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.black54,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '轻点快门，连续拍摄',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.88),
            fontSize: 12,
            fontWeight: FontWeight.w500,
            shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
          ),
        ),
      ],
    );
  }

  Widget _buildDrawer(
    BuildContext context,
    List<Shot> shots,
    double drawerHeight,
    double peek,
    double topInset,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pendingCount =
        shots.where((shot) => shot.status == ShotStatus.pending).length;
    final doneCount = shots
        .where((shot) =>
            shot.status == ShotStatus.done &&
            (shot.answer?.isNotEmpty ?? false))
        .length;
    final dragRange = math.max(drawerHeight - peek, 1).toDouble();
    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: topInset),
              child: shots.isEmpty
                  ? Center(
                      child: Text(
                        '还没有拍摄记录，拍一张试试。',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : PageView.builder(
                      controller: _pageController,
                      itemCount: shots.length,
                      onPageChanged: (index) {
                        if (_pageIndex != index) setState(() => _pageIndex = index);
                      },
                      itemBuilder: (context, index) {
                        final shot = shots[index];
                        return _ShotAnswerCard(
                          store: widget.store,
                          session: widget.session,
                          shot: shot,
                          index: index,
                          total: shots.length,
                          onCopy: shot.status == ShotStatus.done &&
                                  (shot.answer?.isNotEmpty ?? false)
                              ? () => unawaited(_copyAnswer(shot.answer!))
                              : null,
                          onSwipeLeft: index < shots.length - 1
                              ? () => _goToPage(index + 1)
                              : null,
                          onSwipeRight: index > 0 ? () => _goToPage(index - 1) : null,
                        );
                      },
                    ),
            ),
          ),
          SizedBox(height: topInset),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggleDrawer,
            onVerticalDragStart: (_) => _handleDragStart(),
            onVerticalDragUpdate: (details) => _handleDragUpdate(details, dragRange),
            onVerticalDragEnd: _handleDragEnd,
            child: AnimatedBuilder(
              animation: _drawerController,
              builder: (context, child) => Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  12 + MediaQuery.of(context).padding.bottom * _drawerController.value,
                ),
                child: child,
              ),
              child: Row(
                children: [
                  Text(
                    '拍摄记录',
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 8),
                  AnimatedBuilder(
                    animation: _drawerController,
                    builder: (context, _) => Icon(
                      _drawerController.value > 0.5
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  if (shots.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (pendingCount > 0) ...[
                            SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            '$doneCount/${shots.length}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShotAnswerCard extends StatelessWidget {
  const _ShotAnswerCard({
    required this.store,
    required this.session,
    required this.shot,
    required this.index,
    required this.total,
    this.onCopy,
    this.onSwipeLeft,
    this.onSwipeRight,
  });

  final SessionStore store;
  final Session session;
  final Shot shot;
  final int index;
  final int total;
  final VoidCallback? onCopy;
  final VoidCallback? onSwipeLeft;
  final VoidCallback? onSwipeRight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final answer = shot.answer;
    final hasPartialAnswer = answer != null && answer.trim().isNotEmpty;
    final imagePath = store.imagePath(session, shot);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(kRadiusBlock),
        ),
        clipBehavior: Clip.antiAlias,
        child: _ShotAnswerScrollView(
          shot: shot,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: imagePath == null
                        ? null
                        : () => openFullscreenImage(context, imagePath),
                    child: ShotThumbnail(
                      store: store,
                      session: session,
                      shot: shot,
                      size: 54,
                      radius: 14,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatClock(shot.createdAt),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusChip(status: shot.status),
                            Text(
                              '${index + 1}/$total',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (onCopy != null)
                    IconButton(
                      tooltip: '复制答案',
                      onPressed: onCopy,
                      icon: const Icon(Icons.copy_rounded, size: 19),
                      style: IconButton.styleFrom(
                        foregroundColor: scheme.onSurfaceVariant,
                        backgroundColor: scheme.surface,
                        fixedSize: const Size(38, 38),
                        padding: EdgeInsets.zero,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              switch (shot.status) {
                ShotStatus.pending => Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(kRadiusTab),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hasPartialAnswer ? '正在生成答案' : '识别中',
                                    style: theme.textTheme.titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  if (!hasPartialAnswer) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      '答案生成后会直接显示在这里，可以继续拍下一张。',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        height: 1.45,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (hasPartialAnswer) ...[
                          const SizedBox(height: 12),
                          AnswerMarkdown(data: answer),
                        ],
                      ],
                    ),
                  ),
                ShotStatus.done => answer == null || answer.isEmpty
                    ? Text(
                        '模型没有返回内容。',
                        style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                      )
                    : AnswerMarkdown(
                        data: answer,
                        onSwipeLeft: onSwipeLeft,
                        onSwipeRight: onSwipeRight,
                      ),
                ShotStatus.error => Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(kRadiusTab),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline_rounded, size: 20, color: scheme.onErrorContainer),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '这张没有识别成功',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: scheme.onErrorContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                shot.error ?? '请检查模型配置后再试。',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onErrorContainer,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              },
            ],
          ),
        ),
      ),
    );
  }
}

class _ShotAnswerScrollView extends StatefulWidget {
  const _ShotAnswerScrollView({
    required this.shot,
    required this.padding,
    required this.child,
  });

  final Shot shot;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  State<_ShotAnswerScrollView> createState() => _ShotAnswerScrollViewState();
}

class _ShotAnswerScrollViewState extends State<_ShotAnswerScrollView> {
  final ScrollController _controller = ScrollController();
  int _lastPendingLength = 0;

  @override
  void didUpdateWidget(covariant _ShotAnswerScrollView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shot = widget.shot;
    final length = shot.answer?.length ?? 0;
    if (shot.status == ShotStatus.pending && length > _lastPendingLength) {
      _lastPendingLength = length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_controller.hasClients) return;
        _controller.jumpTo(_controller.position.maxScrollExtent);
      });
    } else if (shot.status != ShotStatus.pending) {
      _lastPendingLength = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _controller,
      padding: widget.padding,
      child: widget.child,
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  const _OverlayIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.45),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(child: Icon(icon, color: Colors.white, size: 22)),
          ),
        ),
      ),
    );
  }
}

class _CameraLoading extends StatelessWidget {
  const _CameraLoading();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white70),
            SizedBox(height: 16),
            Text('正在准备相机…', style: TextStyle(color: Colors.white70, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

class _CameraErrorView extends StatelessWidget {
  const _CameraErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.photo_camera_rounded, size: 44, color: Colors.white70),
              const SizedBox(height: 16),
              const Text(
                '无法打开相机',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 18),
              FilledButton.tonalIcon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('重试'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(140, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter({required this.rect});

  final Rect rect;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(20));
    final path = Path()..addRRect(rrect);
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5;
    canvas.drawRRect(rrect, shadow);
    final border = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    const dash = 10.0;
    const gap = 6.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), border);
        distance = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ViewfinderPainter oldDelegate) =>
      oldDelegate.rect != rect;
}

class _RatioChip extends StatelessWidget {
  const _RatioChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: selected ? Colors.black : Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _ContinueCaptureButton extends StatelessWidget {
  const _ContinueCaptureButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '继续拍照',
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 4,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: const SizedBox(
            width: 64,
            height: 64,
            child: Icon(Icons.arrow_forward_rounded, size: 30, color: Colors.black87),
          ),
        ),
      ),
    );
  }
}
