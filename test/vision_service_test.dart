import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_answer/channels.dart';
import 'package:quick_answer/models.dart';
import 'package:quick_answer/session_store.dart';
import 'package:quick_answer/vision_api.dart';
import 'package:quick_answer/vision_service.dart';

class _FakeVisionApi implements VisionApi {
  final Map<int, Completer<String>> calls = {};
  final Map<int, String> prompts = {};

  @override
  Future<String> ask({
    required ModelChannel channel,
    required String prompt,
    required Uint8List imageBytes,
  }) {
    final id = imageBytes.first;
    prompts[id] = prompt;
    return (calls[id] = Completer<String>()).future;
  }

  void complete(int id, String value) => calls[id]!.complete(value);

  void fail(int id, Object error) => calls[id]!.completeError(error);
}

Future<void> _waitFor(bool Function() condition) async {
  for (var i = 0; i < 100 && !condition(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(condition(), isTrue);
}

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('quick_answer_vision_');
  });

  tearDown(() async {
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  test('runs at most four requests at a time and allows out-of-order completion', () async {
    final store = SessionStore(directoryProvider: () async => temp);
    await store.init();
    final api = _FakeVisionApi();
    final service = VisionService(
      store: store,
      channels: ChannelStore(),
      api: api,
      channelProvider: () async => const ModelChannel(
        id: 'test',
        name: 'Test',
        baseUrl: 'https://example.com/v1',
        model: 'vision-model',
      ),
      maxConcurrent: 4,
    );
    final session = store.beginSession(PromptChoice.solve);
    final shots = <Shot>[];
    for (var i = 0; i < 6; i++) {
      shots.add(await store.addShot(session, thumbnail: Uint8List.fromList([0])));
    }
    final enqueues = <Future<void>>[];
    for (var i = 0; i < 6; i++) {
      enqueues.add(service.enqueue(
        session: session,
        shot: shots[i],
        prompt: 'prompt',
        imageBytes: Uint8List.fromList([i]),
      ));
    }
    await Future.wait(enqueues);
    await _waitFor(() => api.calls.length == 4);
    expect(api.calls.keys.toSet(), {0, 1, 2, 3});
    expect(shots.every((shot) => shot.status == ShotStatus.pending), isTrue);

    api.complete(2, 'answer-2');
    await _waitFor(() => shots[2].status == ShotStatus.done);
    expect(shots[2].answer, 'answer-2');
    expect(shots[0].status, ShotStatus.pending);
    expect(shots[1].status, ShotStatus.pending);

    await _waitFor(() => api.calls.length == 5);
    expect(api.calls.containsKey(4), isTrue);

    api.fail(0, const VisionApiException('接口或模型不存在（404）'));
    await _waitFor(() => shots[0].status == ShotStatus.error);
    expect(shots[0].error, '接口或模型不存在（404）');
    await _waitFor(() => api.calls.length == 6);

    api.complete(1, 'answer-1');
    api.complete(3, 'answer-3');
    api.complete(4, 'answer-4');
    api.complete(5, 'answer-5');
    await _waitFor(() => shots.every((shot) =>
        shot.status == ShotStatus.done || shot.status == ShotStatus.error));
    expect(shots[1].answer, 'answer-1');
    expect(shots[3].answer, 'answer-3');
    expect(shots[4].answer, 'answer-4');
    expect(shots[5].answer, 'answer-5');
    expect(api.prompts.values.every((prompt) => prompt == 'prompt'), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
}
