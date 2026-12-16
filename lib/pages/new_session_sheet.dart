import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../prompt_tasks.dart';
import '../theme.dart';
import '../widgets.dart';

Future<PromptChoice?> showNewSessionSheet(
  BuildContext context, {
  List<PromptTask> tasks = kDefaultPromptTasks,
}) {
  return showModalBottomSheet<PromptChoice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _NewSessionSheet(tasks: tasks),
  );
}

class _NewSessionSheet extends StatefulWidget {
  const _NewSessionSheet({required this.tasks});

  final List<PromptTask> tasks;

  @override
  State<_NewSessionSheet> createState() => _NewSessionSheetState();
}

class _NewSessionSheetState extends State<_NewSessionSheet> {
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _selectedId = _initialTaskId();
  }

  String? _initialTaskId() {
    for (final task in widget.tasks) {
      if (task.id == 'ocr') return task.id;
    }
    return widget.tasks.isEmpty ? null : widget.tasks.first.id;
  }

  PromptTask? get _selected {
    for (final task in widget.tasks) {
      if (task.id == _selectedId) return task;
    }
    return null;
  }

  bool get _canStart => _selected?.prompt.trim().isNotEmpty ?? false;

  PromptChoice? get _choice {
    final task = _selected;
    if (task == null || !_canStart) return null;
    return PromptChoice(taskId: task.id, taskName: task.name, prompt: task.prompt);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = _selected;
    final tasks = widget.tasks;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                '新建任务',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '选定提示词后进入相机，本次任务中不可切换；每张照片都会单独识别。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              const _SectionLabel('提示词类型'),
              if (tasks.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(kRadiusBlock),
                  ),
                  child: Text(
                    '还没有可用的任务提示词，请先到「设置 → 任务提示词」中添加或恢复默认。',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(kRadiusBlock),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < tasks.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            _TaskOption(
                              task: tasks[i],
                              selected: tasks[i].id == _selectedId,
                              onTap: () =>
                                  setState(() => _selectedId = tasks[i].id),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              if (selected != null) ...[
                const SizedBox(height: 20),
                const _SectionLabel('提示词预览'),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 190),
                  child: Container(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(kRadiusBlock),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (selected.description.trim().isNotEmpty) ...[
                            Text(
                              selected.description.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                          Text(
                            selected.prompt,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: _canStart
                    ? () => Navigator.of(context).pop(_choice)
                    : null,
                icon: const Icon(Icons.photo_camera_rounded),
                label: const Text('开始拍摄'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskOption extends StatelessWidget {
  const _TaskOption({
    required this.task,
    required this.selected,
    required this.onTap,
  });

  final PromptTask task;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final description = task.description.trim();
    final foreground = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    return SizedBox(
      width: 92,
      child: Material(
        color: selected ? scheme.primaryContainer : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadiusTab),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppIconWell(
                      icon: task.icon,
                      size: 32,
                      iconSize: 17,
                      primary: selected,
                    ),
                    const Spacer(),
                    if (selected)
                      Icon(
                        Icons.check_circle_rounded,
                        size: 18,
                        color: scheme.primary,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  task.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: foreground,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      height: 1.35,
                      color: selected
                          ? scheme.onPrimaryContainer.withValues(alpha: 0.8)
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
