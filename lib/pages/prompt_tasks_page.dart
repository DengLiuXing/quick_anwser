import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets.dart';
import 'prompt_task_edit_page.dart';

class PromptTasksPage extends StatelessWidget {
  const PromptTasksPage({super.key, required this.settings});

  final SettingsStore settings;

  void _edit(BuildContext context, PromptTask? task) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PromptTaskEditPage(settings: settings, task: task),
      ),
    );
  }

  Future<void> _restoreDefaults(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('恢复默认任务提示词？'),
        content: const Text(
          '将覆盖当前全部任务配置（包括已修改和新增的任务），恢复为 翻译、识别文字、解答题目。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('恢复默认'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await settings.restoreDefaultPromptTasks();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('任务提示词'),
        actions: [
          TextButton(
            onPressed: () => _restoreDefaults(context),
            child: const Text('恢复默认'),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final tasks = settings.promptTasks;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              AppCard(
                padding: const EdgeInsets.all(18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(kRadiusTab),
                      ),
                      child: Icon(Icons.checklist_rounded, color: scheme.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '任务在设置里统一管理',
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '这里添加、修改或删除的任务会同步出现在「新建任务」列表里，新建任务时默认预选「识别文字」。修改或删除不影响已经创建的历史任务。',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Text(
                    '任务列表',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    '${tasks.length} 个',
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (tasks.isEmpty)
                AppCard(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 26),
                  child: Column(
                    children: [
                      Icon(Icons.playlist_remove_rounded, size: 36, color: scheme.onSurfaceVariant),
                      const SizedBox(height: 12),
                      Text(
                        '还没有任务提示词',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '点击下方按钮添加任务，或使用右上角恢复默认。',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (var i = 0; i < tasks.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _TaskCard(task: tasks[i], onEdit: () => _edit(context, tasks[i])),
                ],
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: () => _edit(context, null),
                icon: const Icon(Icons.add_rounded),
                label: const Text('添加任务提示词'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task, required this.onEdit});

  final PromptTask task;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final description = task.description.trim();
    final promptLine = task.prompt.replaceAll('\n', ' ').trim();
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 8, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(kRadiusTab),
              ),
              child: Icon(task.icon, color: scheme.primary, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          task.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    promptLine.isEmpty ? '未填写提示词' : promptLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onEdit,
              tooltip: '编辑任务提示词',
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
