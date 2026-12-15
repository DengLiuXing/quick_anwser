import 'package:material_ui/material_ui.dart';

import '../api_log.dart';
import '../theme.dart';

class ApiLogPage extends StatelessWidget {
  const ApiLogPage({super.key, required this.log});

  final ApiLogStore log;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('请求日志'),
        actions: [
          ListenableBuilder(
            listenable: log,
            builder: (context, _) => TextButton(
              onPressed: log.entries.isEmpty ? null : log.clear,
              child: const Text('清空'),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: log,
        builder: (context, _) {
          final entries = log.entries;
          if (entries.isEmpty) {
            return Center(
              child: Text(
                '还没有请求记录，拍一张后会出现在这里。',
                style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) => _LogCard(entry: entries[index]),
          );
        },
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.entry});

  final ApiLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ok = entry.ok;
    final effort = switch (entry.effort) {
      'off' => '不思考',
      'low' => '低',
      'medium' => '中',
      'high' => '高',
      _ => '默认',
    };
    final ms = entry.duration.inMilliseconds;
    final duration = ms >= 1000 ? '${(ms / 1000).toStringAsFixed(2)} s' : '$ms ms';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(kRadiusBlock),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                size: 18,
                color: ok ? scheme.primary : scheme.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${entry.model} · 思考$effort',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                duration,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: ok ? scheme.primary : scheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${_time(entry.startedAt)} → ${_time(entry.finishedAt)}',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            '输入：提示词 ${entry.promptChars} 字 · 图片 ${(entry.imageBytes / 1024).toStringAsFixed(0)} KB',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          Text(
            '输出：回答 ${entry.answerChars} 字 · 思考 ${entry.reasoningChars} 字'
            '${entry.reasoningChars == 0 ? '（未思考）' : ''}',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (!ok) ...[
            const SizedBox(height: 6),
            Text(
              entry.error!,
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ],
        ],
      ),
    );
  }

  static String _time(DateTime value) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(value.month)}-${two(value.day)} '
        '${two(value.hour)}:${two(value.minute)}:${two(value.second)}';
  }
}
