import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'models.dart';
import 'session_store.dart';
import 'theme.dart';
import 'widgets.dart';

/// 拍摄记录抽屉里的单张答案卡片：缩略图、时间/状态/页码、复制按钮和答案正文。
class ShotAnswerCard extends StatelessWidget {
  const ShotAnswerCard({
    super.key,
    required this.store,
    required this.session,
    required this.shot,
    required this.index,
    required this.total,
    this.padding = const EdgeInsets.fromLTRB(14, 2, 14, 14),
    this.imageRotation,
    this.onCopy,
    this.onSwipeLeft,
    this.onSwipeRight,
  });

  final SessionStore store;
  final Session session;
  final Shot shot;
  final int index;
  final int total;
  final EdgeInsetsGeometry padding;
  final ValueListenable<double>? imageRotation;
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
      padding: padding,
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
                        : () => openFullscreenImage(
                            context,
                            imagePath,
                            gravityRotation: imageRotation,
                          ),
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
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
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
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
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
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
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
                        Icon(
                          Icons.error_outline_rounded,
                          size: 20,
                          color: scheme.onErrorContainer,
                        ),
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
