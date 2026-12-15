import 'dart:async';
import 'dart:typed_data';

import 'channels.dart';
import 'models.dart';
import 'session_store.dart';
import 'vision_api.dart';

typedef ChannelProvider = Future<ModelChannel> Function();

class VisionService {
  VisionService({
    required this.store,
    required ChannelStore channels,
    VisionApi? api,
    ChannelProvider? channelProvider,
    this.maxConcurrent = 4,
  })  : _api = api ?? OpenAiVisionClient(),
        _channelProvider = channelProvider ?? channels.resolveActiveChannel,
        assert(maxConcurrent > 0);

  final SessionStore store;
  final VisionApi _api;
  final ChannelProvider _channelProvider;
  final int maxConcurrent;
  final List<_VisionJob> _queue = [];
  int _active = 0;

  Future<void> enqueue({
    required Session session,
    required Shot shot,
    required String prompt,
    required Uint8List imageBytes,
  }) async {
    if (shot.status != ShotStatus.pending) return;
    final ModelChannel channel;
    try {
      channel = await _channelProvider();
    } catch (error) {
      await store.failShot(session, shot, '读取模型配置失败：$error');
      return;
    }
    if (shot.status != ShotStatus.pending) return;
    _queue.add(_VisionJob(
      session: session,
      shot: shot,
      prompt: prompt,
      imageBytes: imageBytes,
      channel: channel,
    ));
    _pump();
  }

  void _pump() {
    while (_active < maxConcurrent && _queue.isNotEmpty) {
      final job = _queue.removeAt(0);
      _active++;
      unawaited(_run(job));
    }
  }

  Future<void> _run(_VisionJob job) async {
    try {
      final answer = await _api.ask(
        channel: job.channel,
        prompt: job.prompt,
        imageBytes: job.imageBytes,
        onDelta: (chunk) => store.appendShotAnswer(job.session, job.shot, chunk),
      );
      await store.completeShot(job.session, job.shot, answer);
    } catch (error) {
      final message = error is VisionApiException ? error.message : '识别失败：$error';
      await store.failShot(job.session, job.shot, message);
    } finally {
      _active--;
      _pump();
    }
  }
}

class _VisionJob {
  const _VisionJob({
    required this.session,
    required this.shot,
    required this.prompt,
    required this.imageBytes,
    required this.channel,
  });

  final Session session;
  final Shot shot;
  final String prompt;
  final Uint8List imageBytes;
  final ModelChannel channel;
}
