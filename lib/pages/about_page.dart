import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key, this.version = '1.2.0'});

  final String version;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('应用关于')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          AppCard(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
            child: Column(
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(kRadiusBlock),
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 38),
                ),
                const SizedBox(height: 16),
                Text(kAppName, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 4),
                Text(
                  'InstaAnswer',
                  style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                Text(
                  '版本 $version',
                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                Text(
                  '选好任务，拍下即得答案。用多模态大模型批量识别题目、文字与画面，把一次思考压缩成一次快门。',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('你的数据', style: theme.textTheme.titleMedium),
                const SizedBox(height: 16),
                const _InfoRow(
                  icon: Icons.key_rounded,
                  title: 'API Key',
                  body: '只保存在本机的系统安全存储中，不会写入任务记录。',
                ),
                const SizedBox(height: 14),
                const _InfoRow(
                  icon: Icons.image_outlined,
                  title: '照片与历史',
                  body: '每张照片压缩后直接发送到当前配置的模型服务，不经过其他服务器。任务只在本机保存缩略图与答案，不保存原图。',
                ),
                const SizedBox(height: 14),
                const _InfoRow(
                  icon: Icons.lock_outline_rounded,
                  title: '本地优先',
                  body: '识别结束后即可离线查看历史答案；离开相机页面后，未完成的识别仍会在后台继续。',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: kAppName,
              applicationVersion: version,
              applicationLegalese: '用 Flutter 构建',
            ),
            icon: const Icon(Icons.description_outlined),
            label: const Text('查看开源许可'),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(kRadiusTab),
          ),
          child: Icon(icon, size: 20, color: scheme.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(
                body,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
