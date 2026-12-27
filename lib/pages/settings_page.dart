import 'package:material_ui/material_ui.dart';

import '../channels.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets.dart';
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _GroupLabel('模型与任务'),
          AppCard(
            padding: EdgeInsets.zero,
            radius: kRadiusBlock,
            child: Column(
              children: [
                ListenableBuilder(
                  listenable: channels,
                  builder: (context, _) {
                    final active = channels.activeChannel;
                    return ListTile(
                      leading: AppIconWell(icon: Icons.tune_rounded, size: 38, iconSize: 19),
                      title: const Text('模型配置'),
                      subtitle: Text(
                        active == null
                            ? '尚未配置渠道，点击添加'
                            : '当前渠道：${active.name} · ${active.model}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ModelsPage(channels: channels),
                        ),
                      ),
                    );
                  },
                ),
                Divider(height: 1, color: scheme.surfaceContainerHighest),
                ListenableBuilder(
                  listenable: settings,
                  builder: (context, _) {
                    final count = settings.promptTasks.length;
                    return ListTile(
                      leading: AppIconWell(
                        icon: Icons.checklist_rounded,
                        size: 38,
                        iconSize: 19,
                      ),
                      title: const Text('任务提示词'),
                      subtitle: Text(
                        count == 0 ? '暂无任务，点击添加' : '$count 个任务 · 新建任务时可选',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PromptTasksPage(settings: settings),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _GroupLabel('拍摄'),
          AppCard(
            padding: EdgeInsets.zero,
            radius: kRadiusBlock,
            child: ListenableBuilder(
              listenable: settings,
              builder: (context, _) => SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                title: const Text('拍照后自动展开结果抽屉'),
                subtitle: const Text('开启后拍完即显示识别卡片；关闭则留在相机连续拍摄，稍后手动下拉查看。'),
                value: settings.autoOpenDrawer,
                onChanged: settings.setAutoOpenDrawer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
