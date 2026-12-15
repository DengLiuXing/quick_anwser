import 'package:material_ui/material_ui.dart';

import '../api_log.dart';
import '../channels.dart';
import '../format.dart';
import '../models.dart';
import '../session_store.dart';
import '../settings.dart';
import '../theme.dart';
import '../vision_service.dart';
import '../widgets.dart';
import 'about_page.dart';
import 'camera_page.dart';
import 'log_page.dart';
import 'models_page.dart';
import 'new_session_sheet.dart';
import 'session_detail_page.dart';
import 'settings_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.store,
    required this.channels,
    required this.vision,
    this.apiLog,
    this.settings,
  });

  final SessionStore store;
  final ChannelStore channels;
  final VisionService vision;
  final ApiLogStore? apiLog;
  final SettingsStore? settings;

  void _openModels(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ModelsPage(channels: channels)),
    );
  }

  void _openAbout(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AboutPage()),
    );
  }

  void _openLogs(BuildContext context) {
    final log = apiLog;
    if (log == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ApiLogPage(log: log)),
    );
  }

  void _openSettings(BuildContext context) {
    final store = settings;
    if (store == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(settings: store, channels: channels),
      ),
    );
  }

  void _openSession(BuildContext context, Session session) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SessionDetailPage(store: store, session: session),
      ),
    );
  }

  Future<void> _startNewTask(BuildContext context) async {
    final choice = await showNewSessionSheet(
      context,
      tasks: settings?.promptTasks ?? kDefaultPromptTasks,
    );
    if (choice == null || !context.mounted) return;
    final session = store.beginSession(choice);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CameraPage(
          session: session,
          store: store,
          channels: channels,
          vision: vision,
          settings: settings,
        ),
      ),
    );
    await store.removeIfEmpty(session);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([store, channels]),
          builder: (context, _) {
            final sessions = store.sessions;
            final active = channels.activeChannel;
            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                    children: [
                      _Header(
                        onAbout: () => _openAbout(context),
                        onLogs: apiLog == null ? null : () => _openLogs(context),
                        onSettings:
                            settings == null ? null : () => _openSettings(context),
                      ),
                      const SizedBox(height: 14),
                      _ChannelPill(
                        channel: active,
                        onTap: () => _openModels(context),
                      ),
                      const SizedBox(height: 22),
                      if (sessions.isEmpty)
                        const _EmptyState()
                      else ...[
                        Row(
                          children: [
                            Text(
                              '历史任务',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${sessions.length} 条',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        for (var i = 0; i < sessions.length; i++) ...[
                          if (i > 0) const SizedBox(height: 12),
                          _SessionCard(
                            store: store,
                            session: sessions[i],
                            onTap: () => _openSession(context, sessions[i]),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                  child: FilledButton.icon(
                    onPressed: () => _startNewTask(context),
                    icon: const Icon(Icons.photo_camera_rounded),
                    label: const Text('新建任务'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.onAbout,
    this.onLogs,
    this.onSettings,
  });

  final VoidCallback onAbout;
  final VoidCallback? onLogs;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                kAppName,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '选好任务，拍下即得答案',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        PopupMenuButton<String>(
          tooltip: '更多',
          icon: const Icon(Icons.more_horiz_rounded),
          offset: const Offset(0, 8),
          style: IconButton.styleFrom(
            backgroundColor: scheme.surface,
            foregroundColor: scheme.onSurface,
            fixedSize: const Size(46, 46),
            padding: EdgeInsets.zero,
            shape: const CircleBorder(),
          ),
          onSelected: (value) {
            if (value == 'about') onAbout();
            if (value == 'logs') onLogs?.call();
            if (value == 'settings') onSettings?.call();
          },
          itemBuilder: (context) => [
            if (onLogs != null)
              PopupMenuItem<String>(
                value: 'logs',
                child: Row(
                  children: const [
                    Icon(Icons.receipt_long_rounded, size: 20),
                    SizedBox(width: 12),
                    Text('请求日志'),
                  ],
                ),
              ),
            if (onSettings != null)
              PopupMenuItem<String>(
                value: 'settings',
                child: Row(
                  children: const [
                    Icon(Icons.settings_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('设置'),
                  ],
                ),
              ),
            PopupMenuItem<String>(
              value: 'about',
              child: Row(
                children: const [
                  Icon(Icons.info_outline_rounded, size: 20),
                  SizedBox(width: 12),
                  Text('应用关于'),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChannelPill extends StatelessWidget {
  const _ChannelPill({required this.channel, required this.onTap});

  final ModelChannel channel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: scheme.surface,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 17, color: scheme.primary),
                const SizedBox(width: 8),
                Text(
                  '当前模型',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${channel.name} · ${channel.model}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, size: 20, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 26),
      child: Column(
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(kRadiusBlock),
            ),
            child: Icon(Icons.auto_awesome_rounded, size: 36, color: scheme.primary),
          ),
          const SizedBox(height: 18),
          Text('还没有任务', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            '选一个提示词，拍下题目或画面，答案会直接出现在相机上方。',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.store,
    required this.session,
    required this.onTap,
  });

  final SessionStore store;
  final Session session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shots = session.shots;
    final thumbs = shots.length > 3 ? shots.sublist(shots.length - 3) : shots;
    final title = '${session.promptName}任务';
    return AppCard(
      padding: const EdgeInsets.all(18),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PromptLabelChip(label: session.promptName),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        formatSessionTime(session.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _stats(session),
                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (thumbs.isNotEmpty) ...[
            const SizedBox(width: 14),
            SizedBox(
              width: 48 + (thumbs.length - 1) * 28,
              height: 48,
              child: Stack(
                children: [
                  for (var i = 0; i < thumbs.length; i++)
                    Positioned(
                      left: i * 28,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(kRadiusTab),
                        ),
                        child: ShotThumbnail(
                          store: store,
                          session: session,
                          shot: thumbs[i],
                          size: 44,
                          radius: kRadiusTab - 2,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _stats(Session session) {
  final pending = session.shots.where((shot) => shot.status == ShotStatus.pending).length;
  final done = session.shots.where((shot) => shot.status == ShotStatus.done).length;
  final error = session.shots.where((shot) => shot.status == ShotStatus.error).length;
  final parts = <String>[];
  if (done > 0) parts.add('$done 已答');
  if (pending > 0) parts.add('$pending 识别中');
  if (error > 0) parts.add('$error 失败');
  final count = '${session.shots.length} 张';
  return parts.isEmpty ? count : '$count · ${parts.join(' · ')}';
}
