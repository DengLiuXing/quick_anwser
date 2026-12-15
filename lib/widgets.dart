import 'dart:io';

// flutter_markdown 的样式表要求 flutter/material 的 ThemeData，仅用于生成基础调色板。
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as material;
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'session_store.dart';
import 'theme.dart';

MarkdownStyleSheet buildMarkdownStyleSheet(ThemeData theme) {
  final raw = theme.brightness == Brightness.dark
      ? material.ThemeData.dark(useMaterial3: true)
      : material.ThemeData.light(useMaterial3: true);
  final base = raw.copyWith(
    textTheme: raw.textTheme.copyWith(
      bodyMedium: raw.textTheme.bodyMedium?.copyWith(fontSize: 14) ??
          const material.TextStyle(fontSize: 14),
    ),
  );
  TextStyle sized(TextStyle? style, double fallback) =>
      (style ?? const TextStyle()).copyWith(fontSize: style?.fontSize ?? fallback);

  return MarkdownStyleSheet.fromTheme(base).copyWith(
    p: sized(theme.textTheme.bodyLarge, 16).copyWith(height: 1.62),
    h1: sized(theme.textTheme.headlineSmall, 24).copyWith(fontWeight: FontWeight.w700),
    h2: sized(theme.textTheme.titleLarge, 20).copyWith(fontWeight: FontWeight.w700),
    h3: sized(theme.textTheme.titleMedium, 17).copyWith(fontWeight: FontWeight.w700),
    h4: sized(theme.textTheme.titleSmall, 16).copyWith(fontWeight: FontWeight.w600),
    h5: sized(theme.textTheme.titleSmall, 16),
    h6: sized(theme.textTheme.titleSmall, 16),
    code: sized(theme.textTheme.bodyMedium, 14).copyWith(fontFamily: 'monospace'),
    listBullet: sized(theme.textTheme.bodyLarge, 16),
    blockquoteDecoration: BoxDecoration(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      borderRadius: BorderRadius.circular(kRadiusTab),
    ),
    codeblockDecoration: BoxDecoration(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(kRadiusTab),
    ),
    blockSpacing: 8,
  );
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(20),
    this.radius = kRadiusCard,
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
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
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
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
    final path = store.thumbnailPath(session, shot);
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

class PromptKindChip extends StatelessWidget {
  const PromptKindChip({super.key, required this.kind});

  final PromptKind kind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(kRadiusBadge),
      ),
      child: Text(
        kind.label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
