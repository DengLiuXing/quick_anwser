import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../settings.dart';
import '../widgets.dart';

class PromptTaskEditPage extends StatefulWidget {
  const PromptTaskEditPage({
    super.key,
    required this.settings,
    this.task,
  });

  final SettingsStore settings;
  final PromptTask? task;

  @override
  State<PromptTaskEditPage> createState() => _PromptTaskEditPageState();
}

class _PromptTaskEditPageState extends State<PromptTaskEditPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _promptController;
  late String _iconKey;
  bool _saving = false;

  bool get _existing => widget.task != null;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _nameController = TextEditingController(text: task?.name ?? '');
    _descriptionController = TextEditingController(text: task?.description ?? '');
    _promptController = TextEditingController(text: task?.prompt ?? '');
    final iconKey = task?.iconKey ?? kDefaultPromptTaskIconKey;
    _iconKey = kPromptTaskIcons.containsKey(iconKey) ? iconKey : kDefaultPromptTaskIconKey;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _promptController.dispose();
    super.dispose();
  }

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) return '请填写$label';
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final existing = widget.task;
    final task = PromptTask(
      id: existing?.id ?? 'task-${DateTime.now().microsecondsSinceEpoch}',
      name: _nameController.text.trim(),
      description: _descriptionController.text.trim(),
      prompt: _promptController.text.trim(),
      iconKey: _iconKey,
    );
    try {
      await widget.settings.upsertPromptTask(task);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('保存失败：$error')),
      );
    }
  }

  Future<void> _delete() async {
    final task = widget.task;
    if (task == null || _saving) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这个任务提示词？'),
        content: Text('“${task.name}”将从新建任务列表中移除，已创建的历史任务不受影响。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _saving = true);
    try {
      await widget.settings.deletePromptTask(task.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('删除失败：$error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hintStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      height: 1.5,
    );
    return Scaffold(
      appBar: AppBar(title: Text(_existing ? '编辑任务提示词' : '添加任务提示词')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('任务配置', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    '名称与描述会显示在新建任务列表里；提示词会随每张照片一起发送给模型。',
                    style: hintStyle,
                  ),
                  const SizedBox(height: 18),
                  const _FieldLabel('图标'),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final entry in kPromptTaskIcons.entries)
                        _IconChoice(
                          icon: entry.value,
                          selected: _iconKey == entry.key,
                          onTap: () => setState(() => _iconKey = entry.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const _FieldLabel('任务名称'),
                  TextFormField(
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(hintText: '例如：识别文字、翻译、表格提取'),
                    validator: (value) => _required(value, '任务名称'),
                  ),
                  const SizedBox(height: 16),
                  const _FieldLabel('任务描述'),
                  TextFormField(
                    controller: _descriptionController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(hintText: '例如：按原样提取图片中的文字'),
                  ),
                  const SizedBox(height: 16),
                  const _FieldLabel('任务提示词'),
                  TextFormField(
                    controller: _promptController,
                    minLines: 5,
                    maxLines: 12,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    decoration: const InputDecoration(hintText: '输入发送给模型的完整提示词…'),
                    validator: (value) => _required(value, '任务提示词'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '保存中…' : '保存'),
            ),
            if (_existing) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _saving ? null : _delete,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('删除任务提示词'),
                style: TextButton.styleFrom(
                  foregroundColor: scheme.error,
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            icon,
            size: 22,
            color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge,
      ),
    );
  }
}
