import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:quick_answer/channels.dart';
import 'package:quick_answer/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('fresh install starts with no channels and no active channel', () async {
    SharedPreferences.setMockInitialValues({});
    final store = ChannelStore();
    await store.ensureLoaded();

    expect(store.channels, isEmpty);
    expect(store.activeChannel, isNull);
    await expectLater(store.resolveActiveChannel(), throwsStateError);

    final reloaded = ChannelStore();
    await reloaded.ensureLoaded();
    expect(reloaded.channels, isEmpty);
    expect(reloaded.activeChannel, isNull);
  });

  test('adding the first channel activates it and persists the choice', () async {
    SharedPreferences.setMockInitialValues({});
    final store = ChannelStore();
    await store.ensureLoaded();

    const custom = ModelChannel(
      id: 'custom',
      name: '自建',
      baseUrl: 'https://example.com/v1',
      model: 'vision',
    );
    await store.upsertChannel(custom);

    expect(store.channels.single.id, custom.id);
    expect(store.activeChannel?.id, custom.id);

    final reloaded = ChannelStore();
    await reloaded.ensureLoaded();
    expect(reloaded.channels.single.id, custom.id);
    expect(reloaded.activeChannel?.id, custom.id);
  });

  test('keeps existing channels saved by earlier versions', () async {
    SharedPreferences.setMockInitialValues({
      'quick_answer.channels.v1': jsonEncode([
        {
          'id': 'deepseek',
          'name': 'DeepSeek',
          'baseUrl': 'https://api.deepseek.com',
          'model': 'deepseek-flash',
        },
      ]),
    });
    final store = ChannelStore();
    await store.ensureLoaded();

    expect(store.channels.single.name, 'DeepSeek');
    expect(store.activeChannel?.id, 'deepseek');
  });
}
