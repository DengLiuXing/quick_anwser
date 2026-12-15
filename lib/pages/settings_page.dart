import 'package:material_ui/material_ui.dart';

import '../channels.dart';
import '../settings.dart';
import '../theme.dart';
import 'models_page.dart';
import 'prompt_tasks_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.settings,
    required this.channels,
  });

  final SettingsStore settings;
  final ChannelStore channels;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(kRadiusBlock),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListenableBuilder(
                  listenable: channels,
                  builder: (context, _) {
                    final active = channels.activeChannel;
                    return ListTile(
                      leading: const Icon(Icons.tune_rounded),
                      title: const Text('模型配置'),
                      subtitle: Text('当前渠道：${active.name} · ${active.model}'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ModelsPage(channels: channels),
                        ),
                      ),
                    );
                  },
                ),
                Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
                ListenableBuilder(
                  listenable: settings,
                  builder: (context, _) {
                    final count = settings.promptTasks.length;
                    return ListTile(
                      leading: const Icon(Icons.checklist_rounded),
                      title: const Text('任务提示词'),
                      subtitle: Text(count == 0 ? '暂无任务，点击添加' : '$count 个任务 · 新建任务时可选'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PromptTasksPage(settings: settings),
                        ),
                      ),
                    );
                  },
                ),
                Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
                ListenableBuilder(
                  listenable: settings,
                  builder: (context, _) => SwitchListTile(
                    title: const Text('拍照后自动展开结果抽屉'),
                    subtitle: const Text(
                      '开启：拍完立即下拉显示识别中的卡片。关闭：留在相机连续拍摄，稍后手动下拉查看，适合批量拍照再统一复盘。',
                    ),
                    value: settings.autoOpenDrawer,
                    onChanged: settings.setAutoOpenDrawer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
