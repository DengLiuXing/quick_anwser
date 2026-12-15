import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../prompt_tasks.dart';
import '../theme.dart';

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
  final ExpansibleController _modeController = ExpansibleController();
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
  void dispose() {
    _modeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = _selected;
    final tasks = widget.tasks;
    final cardColor = scheme.surfaceContainerHighest.withValues(alpha: 0.45);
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
                    color: cardColor,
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
                ExpansionTile(
                  controller: _modeController,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(kRadiusBlock),
                  ),
                  collapsedShape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(kRadiusBlock),
                  ),
                  clipBehavior: Clip.antiAlias,
                  backgroundColor: cardColor,
                  collapsedBackgroundColor: cardColor,
                  textColor: scheme.onSurface,
                  collapsedTextColor: scheme.onSurface,
                  iconColor: scheme.onSurfaceVariant,
                  collapsedIconColor: scheme.onSurfaceVariant,
                  tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  childrenPadding: const EdgeInsets.only(bottom: 6),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      selected?.icon ?? Icons.auto_awesome_rounded,
                      size: 22,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  title: Text(
                    selected?.name ?? '选择任务',
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  subtitle: selected != null && selected.description.trim().isNotEmpty
                      ? Text(
                          selected.description,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        )
                      : null,
                  children: [
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 16,
                      endIndent: 16,
                      color: scheme.outlineVariant.withValues(alpha: 0.6),
                    ),
                    const SizedBox(height: 6),
                    RadioGroup<String>(
                      groupValue: _selectedId,
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _selectedId = value);
                        _modeController.collapse();
                      },
                      child: Column(
                        children: [
                          for (final task in tasks)
                            RadioListTile<String>(
                              value: task.id,
                              secondary: Icon(
                                task.icon,
                                size: 22,
                                color: _selectedId == task.id
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                              controlAffinity: ListTileControlAffinity.trailing,
                              activeColor: scheme.primary,
                              selected: _selectedId == task.id,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                              title: Text(
                                task.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: task.description.trim().isEmpty
                                  ? null
                                  : Text(
                                      task.description,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        height: 1.35,
                                      ),
                                    ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              if (selected != null) ...[
                const SizedBox(height: 20),
                const _SectionLabel('提示词预览'),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 190),
                  child: Container(
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(kRadiusBlock),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                      child: Text(
                        selected.prompt,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.6,
                        ),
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
