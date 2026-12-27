import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../models.dart';
import '../session_store.dart';
import '../theme.dart';
import '../widgets.dart';

class SessionDetailPage extends StatelessWidget {
  const SessionDetailPage({
    super.key,
    required this.store,
    required this.session,
  });

  final SessionStore store;
  final Session session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('任务回顾')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final shots = List<Shot>.of(session.shots);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        PromptLabelChip(label: session.promptName),
                        const Spacer(),
                        Text(
                          formatSessionTime(session.createdAt),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '提示词',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      session.prompt,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _summary(shots),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Text(
                    '拍摄记录',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    '${shots.length} 张',
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (shots.isEmpty)
                AppCard(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      '这次任务还没有拍摄内容',
                      style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                )
              else
                for (var i = 0; i < shots.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _ShotSummaryCard(
                    store: store,
                    session: session,
                    shot: shots[i],
                  ),
                ],
            ],
          );
        },
      ),
    );
  }
}

String _summary(List<Shot> shots) {
  var pending = 0;
  var done = 0;
  var error = 0;
  for (final shot in shots) {
    switch (shot.status) {
      case ShotStatus.pending:
        pending++;
      case ShotStatus.done:
        done++;
      case ShotStatus.error:
        error++;
    }
  }
  final parts = <String>[];
  if (done > 0) parts.add('已完成 $done');
  if (pending > 0) parts.add('识别中 $pending');
  if (error > 0) parts.add('失败 $error');
  return parts.isEmpty ? '还没有拍摄' : parts.join(' · ');
}

class _ShotSummaryCard extends StatelessWidget {
  const _ShotSummaryCard({
    required this.store,
    required this.session,
    required this.shot,
  });

  final SessionStore store;
  final Session session;
  final Shot shot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    String? markdownPreview;
    String? plainPreview;
    var previewColor = scheme.onSurface;
    switch (shot.status) {
      case ShotStatus.pending:
        final partial = shot.answer?.trim() ?? '';
        if (partial.isEmpty) {
          plainPreview = '正在识别这张照片…';
          previewColor = scheme.onSurfaceVariant;
        } else {
          markdownPreview = previewAnswerText(partial);
        }
      case ShotStatus.done:
        final answer = shot.answer?.trim() ?? '';
        if (answer.isEmpty) {
          plainPreview = '已完成，但答案为空';
        } else {
          markdownPreview = previewAnswerText(answer);
        }
      case ShotStatus.error:
        final error = shot.error?.trim() ?? '';
        plainPreview = error.isEmpty ? '识别失败' : error;
        previewColor = scheme.error;
    }
    return AppCard(
      radius: kRadiusBlock,
      padding: const EdgeInsets.all(16),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ShotDetailPage(store: store, session: session, shot: shot),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShotThumbnail(
            store: store,
            session: session,
            shot: shot,
            size: 64,
            radius: kRadiusTab,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      formatClock(shot.createdAt),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusChip(status: shot.status),
                  ],
                ),
                const SizedBox(height: 8),
                if (markdownPreview != null)
                  IgnorePointer(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 96),
                      child: ClipRect(
                        child: ShaderMask(
                          blendMode: BlendMode.dstIn,
                          shaderCallback: (bounds) => const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.white, Colors.white, Colors.transparent],
                            stops: [0, 0.82, 1],
                          ).createShader(bounds),
                          child: OverflowBox(
                            alignment: Alignment.topLeft,
                            minHeight: 0,
                            maxHeight: double.infinity,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: AnswerMarkdown(
                                data: markdownPreview,
                                compact: true,
                                selectable: false,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Text(
                    plainPreview ?? '',
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.5,
                      color: previewColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class ShotDetailPage extends StatelessWidget {
  const ShotDetailPage({
    super.key,
    required this.store,
    required this.session,
    required this.shot,
  });

  final SessionStore store;
  final Session session;
  final Shot shot;

  Future<void> _copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('拍摄详情')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final path = store.imagePath(session, shot);
          final answer = shot.answer?.trim() ?? '';
          final done = shot.status == ShotStatus.done && answer.isNotEmpty;
          final placeholder = Container(
            color: scheme.surface,
            alignment: Alignment.center,
            child: Icon(Icons.image_outlined, size: 44, color: scheme.onSurfaceVariant),
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(kRadiusBlock),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      path == null
                          ? placeholder
                          : Image.file(
                              File(path),
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => placeholder,
                            ),
                      if (path != null)
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => openFullscreenImage(context, path),
                            child: Align(
                              alignment: Alignment.bottomRight,
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.5),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.zoom_in_rounded,
                                    size: 20,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  StatusChip(status: shot.status),
                  const SizedBox(width: 8),
                  PromptLabelChip(label: session.promptName),
                  const Spacer(),
                  Text(
                    formatClock(shot.createdAt),
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '拍摄于 ${formatSessionTime(shot.createdAt)}',
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '答案',
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        if (done)
                          TextButton.icon(
                            onPressed: () => _copy(context, answer),
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: const Text('复制'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (shot.status == ShotStatus.pending)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '正在识别中，请稍候…',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      )
                    else if (shot.status == ShotStatus.error)
                      Text(
                        (shot.error?.trim().isNotEmpty ?? false)
                            ? shot.error!.trim()
                            : '识别失败',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: scheme.error,
                          height: 1.6,
                        ),
                      )
                    else if (answer.isEmpty)
                      Text(
                        '模型返回了空答案',
                        style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                      )
                    else
                      AnswerMarkdown(data: answer),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
