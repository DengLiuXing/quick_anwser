import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quick_answer/models.dart';
import 'package:quick_answer/session_store.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('quick_answer_store_');
  });

  tearDown(() async {
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  Future<SessionStore> openStore() async {
    final store = SessionStore(directoryProvider: () async => temp);
    await store.init();
    return store;
  }

  test('persists thumbnail and answer only', () async {
    final store = await openStore();
    final session = store.beginSession(PromptChoice.solve);
    final shot = await store.addShot(session, thumbnail: Uint8List.fromList([1, 2, 3]));
    expect(store.sessions.single.shots.single.status, ShotStatus.pending);
    final thumbPath = store.thumbnailPath(session, shot)!;
    expect(File(thumbPath).existsSync(), isTrue);

    await store.completeShot(session, shot, '答案 42');

    final reloaded = await openStore();
    final loaded = reloaded.sessions.single;
    expect(loaded.promptName, '解答题目');
    expect(loaded.shots.single.status, ShotStatus.done);
    expect(loaded.shots.single.answer, '答案 42');
    expect(File(reloaded.thumbnailPath(loaded, loaded.shots.single)!).existsSync(), isTrue);
    final files = Directory('${temp.path}/sessions/${loaded.id}')
        .listSync()
        .map((entity) => entity.uri.pathSegments.last)
        .toSet();
    expect(files, {'session.json', loaded.shots.single.thumbFile});
  });

  test('marks pending shots as interrupted after restart', () async {
    final store = await openStore();
    final session = store.beginSession(PromptChoice.solve);
    await store.addShot(session, thumbnail: Uint8List.fromList([1]));

    final reloaded = await openStore();
    final shot = reloaded.sessions.single.shots.single;
    expect(shot.status, ShotStatus.error);
    expect(shot.error, kInterruptedMessage);
  });

  test('deletes selected sessions and ignores late completions', () async {
    final store = await openStore();
    final keep = store.beginSession(PromptChoice.solve);
    await store.addShot(keep, thumbnail: Uint8List.fromList([1]));
    final removeA = store.beginSession(PromptChoice.ocr);
    final shotA = await store.addShot(removeA, thumbnail: Uint8List.fromList([2]));
    final removeB = store.beginSession(PromptChoice.translate);
    final shotB = await store.addShot(removeB, thumbnail: Uint8List.fromList([3]));

    final dirA = Directory('${temp.path}/sessions/${removeA.id}');
    final dirB = Directory('${temp.path}/sessions/${removeB.id}');
    final keepDir = Directory('${temp.path}/sessions/${keep.id}');
    expect(dirA.existsSync(), isTrue);
    expect(dirB.existsSync(), isTrue);

    await store.deleteSessions([removeA, removeB]);
    expect(store.sessions.map((session) => session.id), [keep.id]);
    expect(dirA.existsSync(), isFalse);
    expect(dirB.existsSync(), isFalse);
    expect(keepDir.existsSync(), isTrue);

    await store.completeShot(removeA, shotA, '迟到的答案');
    await store.failShot(removeB, shotB, '迟到的失败');
    await expectLater(
      store.addShot(removeA, thumbnail: Uint8List.fromList([4])),
      throwsStateError,
    );
    expect(dirA.existsSync(), isFalse);
    expect(dirB.existsSync(), isFalse);

    final reloaded = await openStore();
    expect(reloaded.sessions.map((session) => session.id), [keep.id]);
  });

  test('removes empty sessions and keeps history sorted when a removed session gets a shot', () async {
    final store = await openStore();
    final first = store.beginSession(PromptChoice.solve);
    await store.removeIfEmpty(first);
    expect(store.sessions, isEmpty);

    await Future<void>.delayed(const Duration(milliseconds: 2));
    final second = store.beginSession(
      const PromptChoice(taskId: 'custom', taskName: '自定义', prompt: '只写答案'),
    );
    expect(store.sessions.map((session) => session.id), [second.id]);

    await store.addShot(first, thumbnail: Uint8List.fromList([1]));
    expect(store.sessions.map((session) => session.id), [second.id, first.id]);
  });
}
