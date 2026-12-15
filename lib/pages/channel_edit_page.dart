import 'package:material_ui/material_ui.dart';

import '../channels.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class ChannelEditPage extends StatefulWidget {
  const ChannelEditPage({
    super.key,
    required this.channels,
    this.channel,
  });

  final ChannelStore channels;
  final ModelChannel? channel;

  @override
  State<ChannelEditPage> createState() => _ChannelEditPageState();
}

class _ChannelEditPageState extends State<ChannelEditPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _baseUrlController;
  late final TextEditingController _modelController;
  late final TextEditingController _apiKeyController;
  bool _obscureKey = true;
  bool _clearKey = false;
  bool _saving = false;
  String _reasoningEffort = 'default';

  @override
  void initState() {
    super.initState();
    final channel = widget.channel;
    _nameController = TextEditingController(text: channel?.name ?? '');
    _baseUrlController = TextEditingController(text: channel?.baseUrl ?? '');
    _modelController = TextEditingController(text: channel?.model ?? '');
    _apiKeyController = TextEditingController();
    _reasoningEffort = channel?.reasoningEffort ?? 'default';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _baseUrlController.dispose();
    _modelController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) return '请填写$label';
    return null;
  }

  String? _validateBaseUrl(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return '请填写接口地址';
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return '请输入以 http:// 或 https:// 开头的完整地址';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final existing = widget.channel;
    final channel = ModelChannel(
      id: existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: _nameController.text.trim(),
      baseUrl: _baseUrlController.text.trim(),
      model: _modelController.text.trim(),
      reasoningEffort: _reasoningEffort == 'default' ? null : _reasoningEffort,
    );
    try {
      if (existing == null) {
        await widget.channels.upsertChannel(
          channel,
          apiKey: _apiKeyController.text.trim(),
        );
      } else if (_clearKey) {
        await widget.channels.upsertChannel(channel, apiKey: '');
      } else {
        final key = _apiKeyController.text.trim();
        await widget.channels.upsertChannel(
          channel,
          apiKey: key.isEmpty ? null : key,
        );
      }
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
    final channel = widget.channel;
    if (channel == null || _saving) return;
    if (widget.channels.channels.length <= 1) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这个渠道？'),
        content: Text('“${channel.name}”及本机保存的 API Key 会被移除，历史任务不受影响。'),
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
      await widget.channels.deleteChannel(channel.id);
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
    final existing = widget.channel;
    final hintStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      height: 1.5,
    );
    return Scaffold(
      appBar: AppBar(title: Text(existing == null ? '添加渠道' : '编辑渠道')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('接口配置', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    '兼容 OpenAI Chat Completions 的多模态模型。每次识别都会把提示词和当前照片一起发送到 chat/completions。',
                    style: hintStyle,
                  ),
                  const SizedBox(height: 18),
                  const _FieldLabel('渠道名称'),
                  TextFormField(
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(hintText: '例如 DeepSeek、公司内网'),
                    validator: (value) => _required(value, '渠道名称'),
                  ),
                  const SizedBox(height: 16),
                  const _FieldLabel('接口地址 Base URL'),
                  TextFormField(
                    controller: _baseUrlController,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      hintText: 'https://api.deepseek.com',
                      helperText: '填基础地址即可自动补全 /chat/completions；也可以直接填完整接口地址。',
                      helperMaxLines: 3,
                    ),
                    validator: _validateBaseUrl,
                  ),
                  const SizedBox(height: 16),
                  const _FieldLabel('模型名'),
                  TextFormField(
                    controller: _modelController,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(hintText: '例如 deepseek-flash'),
                    validator: (value) => _required(value, '模型名'),
                  ),
                  const SizedBox(height: 16),
                  const _FieldLabel('思考强度'),
                  DropdownButtonFormField<String>(
                    initialValue: _reasoningEffort,
                    decoration: const InputDecoration(
                      helperText: '不思考会关闭服务端思考模式；强度越低回答越快。服务不支持时请选“不指定”。',
                      helperMaxLines: 3,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'default', child: Text('不指定（模型默认）')),
                      DropdownMenuItem(value: 'off', child: Text('不思考 · 关闭思考')),
                      DropdownMenuItem(value: 'low', child: Text('低 · 更快')),
                      DropdownMenuItem(value: 'medium', child: Text('中')),
                      DropdownMenuItem(value: 'high', child: Text('高 · 更细致')),
                    ],
                    onChanged: (value) => setState(() => _reasoningEffort = value ?? 'default'),
                  ),
                  const SizedBox(height: 16),
                  const _FieldLabel('API Key'),
                  TextFormField(
                    controller: _apiKeyController,
                    obscureText: _obscureKey,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    onChanged: (value) {
                      if (_clearKey && value.isNotEmpty) {
                        setState(() => _clearKey = false);
                      }
                    },
                    decoration: InputDecoration(
                      hintText: existing == null ? '可留空，适用于本地服务' : '留空表示保持不变',
                      helperText: existing == null
                          ? 'Key 只保存在本机的系统安全存储中。'
                          : '不填写不会覆盖已保存的 Key。',
                      helperMaxLines: 2,
                      suffixIcon: IconButton(
                        tooltip: _obscureKey ? '显示 Key' : '隐藏 Key',
                        onPressed: () => setState(() => _obscureKey = !_obscureKey),
                        icon: Icon(
                          _obscureKey
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  if (existing != null) ...[
                    const SizedBox(height: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(kRadiusTab),
                      onTap: _saving ? null : () => setState(() => _clearKey = !_clearKey),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Checkbox(
                              value: _clearKey,
                              onChanged: _saving
                                  ? null
                                  : (value) => setState(() => _clearKey = value ?? false),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text('清除已保存的 Key', style: theme.textTheme.bodyMedium),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '保存中…' : '保存'),
            ),
            if (existing != null && widget.channels.channels.length > 1) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _saving ? null : _delete,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('删除渠道'),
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
