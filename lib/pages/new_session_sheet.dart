import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../theme.dart';

Future<PromptChoice?> showNewSessionSheet(BuildContext context) {
  return showModalBottomSheet<PromptChoice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _NewSessionSheet(),
  );
}

class _NewSessionSheet extends StatefulWidget {
  const _NewSessionSheet();

  @override
  State<_NewSessionSheet> createState() => _NewSessionSheetState();
}

class _NewSessionSheetState extends State<_NewSessionSheet> {
  final TextEditingController _promptController = TextEditingController();
  PromptKind _kind = PromptKind.translate;

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  PromptChoice get _choice => _kind.isPreset
      ? PromptChoice(kind: _kind, prompt: _kind.presetPrompt)
      : PromptChoice(
          kind: PromptKind.custom,
          prompt: _promptController.text.trim(),
        );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canStart = _kind.isPreset || _promptController.text.trim().isNotEmpty;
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
              _ModeOption(
                icon: Icons.translate_rounded,
                title: '翻译',
                subtitle: '识别文字并翻译成中文',
                selected: _kind == PromptKind.translate,
                onTap: () => setState(() => _kind = PromptKind.translate),
              ),
              const SizedBox(height: 8),
              _ModeOption(
                icon: Icons.text_fields_rounded,
                title: '识别文字',
                subtitle: '按原样提取图片中的文字',
                selected: _kind == PromptKind.ocr,
                onTap: () => setState(() => _kind = PromptKind.ocr),
              ),
              const SizedBox(height: 8),
              _ModeOption(
                icon: Icons.lightbulb_outline_rounded,
                title: '解读题目',
                subtitle: '给出答案和关键步骤',
                selected: _kind == PromptKind.solve,
                onTap: () => setState(() => _kind = PromptKind.solve),
              ),
              const SizedBox(height: 8),
              _ModeOption(
                icon: Icons.edit_outlined,
                title: '自定义',
                subtitle: '自己写提示词',
                selected: _kind == PromptKind.custom,
                onTap: () => setState(() => _kind = PromptKind.custom),
              ),
              const SizedBox(height: 20),
              _SectionLabel(_kind.isPreset ? '提示词预览' : '自定义提示词'),
              const SizedBox(height: 8),
              if (_kind.isPreset)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(kRadiusBlock),
                  ),
                  child: Text(
                    _kind.presetPrompt,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.6,
                    ),
                  ),
                )
              else
                TextField(
                  controller: _promptController,
                  minLines: 3,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: '例如：请只解答照片中的数学题，给出答案和关键步骤。',
                  ),
                ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: canStart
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

class _ModeOption extends StatelessWidget {
  const _ModeOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = selected
        ? scheme.primaryContainer
        : scheme.surfaceContainerHighest.withValues(alpha: 0.45);
    final foreground = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(kRadiusBlock),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 22, color: foreground),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: foreground,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: selected
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_circle_rounded, size: 20, color: scheme.primary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
