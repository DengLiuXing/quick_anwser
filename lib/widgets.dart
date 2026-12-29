import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:material_ui/material_ui.dart';

import 'gravity_rotation.dart';
import 'models.dart';
import 'session_store.dart';
import 'theme.dart';

class AnswerMarkdown extends StatelessWidget {
  const AnswerMarkdown({
    super.key,
    required this.data,
    this.onSwipeLeft,
    this.onSwipeRight,
    this.compact = false,
    this.selectable = true,
  });

  final String data;

  /// 行内横向滚动内容（如代码块）滑到最右端后继续向左滑。
  final VoidCallback? onSwipeLeft;

  /// 行内横向滚动内容滑到最左端后继续向右滑。
  final VoidCallback? onSwipeRight;

  /// 使用更紧凑的字号与间距，适合列表卡片预览。
  final bool compact;

  /// 是否允许长按选择文字；预览卡片通常关闭，避免抢占点击手势。
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final baseTextTheme = compact ? theme.textTheme.bodyMedium : theme.textTheme.bodyLarge;
    final fontSize = compact ? 14.0 : 16.0;
    final bodyStyle = baseTextTheme?.copyWith(
      fontSize: fontSize,
      height: compact ? 1.45 : 1.62,
    );
    final gptMarkdown = GptMarkdown(
      data,
      style: bodyStyle,
      textDirection: Directionality.of(context),
      useDollarSignsForLatex: true,
      styleSheet: GptMarkdownStyleSheet(
        blockSpacing: compact ? 4 : 8,
        heading: compact
            ? HeadingStyle(
                textStyle: baseTextTheme?.copyWith(
                  fontSize: 15,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                ),
                showDivider: false,
              )
            : null,
        latex: LatexStyle(
          textStyle: baseTextTheme?.copyWith(fontSize: fontSize),
          scrollBlockHorizontally: true,
          padding: EdgeInsets.symmetric(vertical: compact ? 2 : 6),
        ),
        blockQuote: BlockQuoteStyle(
          barWidth: 3,
          barColor: scheme.outlineVariant,
          backgroundColor: scheme.surfaceContainerHighest,
        ),
        codeBlock: CodeBlockStyle(
          backgroundColor: scheme.surface,
          borderColor: scheme.outlineVariant,
          borderRadius: const Radius.circular(kRadiusTab),
          fontSize: compact ? 12 : 14,
        ),
        table: TableStyle(
          borderRadius: const Radius.circular(kRadiusTab),
        ),
      ),
    );
    final markdown = selectable ? SelectionArea(child: gptMarkdown) : gptMarkdown;
    if (onSwipeLeft == null && onSwipeRight == null) return markdown;
    return _HorizontalEdgeSwipeListener(
      onSwipeLeft: onSwipeLeft,
      onSwipeRight: onSwipeRight,
      child: markdown,
    );
  }
}

class _HorizontalEdgeSwipeListener extends StatefulWidget {
  const _HorizontalEdgeSwipeListener({
    required this.child,
    this.onSwipeLeft,
    this.onSwipeRight,
  });

  final Widget child;
  final VoidCallback? onSwipeLeft;
  final VoidCallback? onSwipeRight;

  @override
  State<_HorizontalEdgeSwipeListener> createState() => _HorizontalEdgeSwipeListenerState();
}

class _HorizontalEdgeSwipeListenerState extends State<_HorizontalEdgeSwipeListener> {
  static const double _triggerDistance = 48;

  double _overscroll = 0;
  bool _triggered = false;

  bool _onNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.horizontal) return false;
    if (notification is ScrollStartNotification) {
      _overscroll = 0;
      _triggered = false;
    } else if (notification is OverscrollNotification) {
      if (_triggered) return false;
      _overscroll += notification.overscroll;
      if (_overscroll >= _triggerDistance && widget.onSwipeLeft != null) {
        _triggered = true;
        _overscroll = 0;
        widget.onSwipeLeft!();
      } else if (_overscroll <= -_triggerDistance && widget.onSwipeRight != null) {
        _triggered = true;
        _overscroll = 0;
        widget.onSwipeRight!();
      }
    } else if (notification is ScrollUpdateNotification) {
      final metrics = notification.metrics;
      if (metrics.pixels > metrics.minScrollExtent &&
          metrics.pixels < metrics.maxScrollExtent) {
        _overscroll = 0;
      }
    } else if (notification is ScrollEndNotification) {
      _overscroll = 0;
      _triggered = false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onNotification,
      child: widget.child,
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(20),
    this.radius = kRadiusCard,
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(padding: padding, child: child);
    return Material(
      color: color ?? theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      clipBehavior: Clip.antiAlias,
      child: onTap == null && onLongPress == null
          ? content
          : InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              borderRadius: BorderRadius.circular(radius),
              child: content,
            ),
    );
  }
}

class ShotThumbnail extends StatelessWidget {
  const ShotThumbnail({
    super.key,
    required this.store,
    required this.session,
    required this.shot,
    this.size = 56,
    this.radius = kRadiusTab,
  });

  final SessionStore store;
  final Session session;
  final Shot shot;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final placeholder = Container(
      width: size,
      height: size,
      color: theme.colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.image_outlined,
        size: size * 0.4,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    final path = store.imagePath(session, shot);
    if (path == null) {
      return ClipRRect(borderRadius: BorderRadius.circular(radius), child: placeholder);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.file(
        File(path),
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final ShotStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final Color background;
    final Color foreground;
    final String label;
    IconData? icon;
    switch (status) {
      case ShotStatus.pending:
        background = scheme.primaryContainer;
        foreground = scheme.onPrimaryContainer;
        label = '识别中';
      case ShotStatus.done:
        background = scheme.surfaceContainerHighest;
        foreground = scheme.onSurface;
        label = '已完成';
        icon = Icons.check_circle_outline_rounded;
      case ShotStatus.error:
        background = scheme.errorContainer;
        foreground = scheme.onErrorContainer;
        label = '识别失败';
        icon = Icons.error_outline_rounded;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(kRadiusBadge),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status == ShotStatus.pending)
            SizedBox(
              width: 10,
              height: 10,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foreground,
              ),
            )
          else if (icon != null)
            Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class PromptLabelChip extends StatelessWidget {
  const PromptLabelChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(kRadiusBadge),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 列表卡片左侧的图标底块，统一尺寸与配色。
class AppIconWell extends StatelessWidget {
  const AppIconWell({
    super.key,
    required this.icon,
    this.size = 40,
    this.iconSize = 20,
    this.primary = true,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: primary ? scheme.primaryContainer : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(kRadiusTab),
      ),
      child: Icon(
        icon,
        color: primary ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        size: iconSize,
      ),
    );
  }
}

/// 页面内分组标题，右侧可放数量等辅助文字。
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    super.key,
    required this.title,
    this.trailing,
  });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (trailing != null) ...[
          const Spacer(),
          trailing!,
        ],
      ],
    );
  }
}

void openFullscreenImage(
  BuildContext context,
  String path, {
  ValueListenable<double>? gravityRotation,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => FullscreenImagePage(
        path: path,
        gravityRotation: gravityRotation,
      ),
    ),
  );
}

class FullscreenImagePage extends StatelessWidget {
  const FullscreenImagePage({
    super.key,
    required this.path,
    this.gravityRotation,
  });

  final String path;
  final ValueListenable<double>? gravityRotation;

  Widget _buildViewer(double angle) {
    final swapAxes = angle == math.pi / 2 || angle == -math.pi / 2;
    return LayoutBuilder(
      builder: (context, constraints) {
        final logicalWidth =
            swapAxes ? constraints.maxHeight : constraints.maxWidth;
        final logicalHeight =
            swapAxes ? constraints.maxWidth : constraints.maxHeight;
        return ClipRect(
          child: OverflowBox(
            minWidth: 0,
            minHeight: 0,
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            child: Transform.rotate(
              key: const ValueKey('fullscreen-image-rotation'),
              angle: angle,
              child: SizedBox(
                width: logicalWidth,
                height: logicalHeight,
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 5,
                  child: SizedBox(
                    width: logicalWidth,
                    height: logicalHeight,
                    child: Image.file(
                      File(path),
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          size: 56,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final rotation = gravityRotation;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: rotation == null
                ? _buildViewer(0)
                : ValueListenableBuilder<double>(
                    valueListenable: rotation,
                    builder: (context, angle, _) =>
                        _buildViewer(snappedGravityRotation(angle)),
                  ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black45,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
