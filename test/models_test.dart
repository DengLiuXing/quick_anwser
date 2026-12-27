import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:quick_answer/format.dart';
import 'package:quick_answer/models.dart';

void main() {
  group('ModelChannel', () {
    ModelChannel channel(String baseUrl) => ModelChannel(
          id: 'test',
          name: 'Test',
          baseUrl: baseUrl,
          model: 'vision-model',
        );

    test('builds an OpenAI-compatible endpoint without duplicating the path', () {
      expect(channel('https://api.deepseek.com').chatEndpoint, 'https://api.deepseek.com/chat/completions');
      expect(channel('https://api.deepseek.com/').chatEndpoint, 'https://api.deepseek.com/chat/completions');
      expect(channel('https://api.openai.com/v1').chatEndpoint, 'https://api.openai.com/v1/chat/completions');
      expect(
        channel('https://example.com/v1/chat/completions').chatEndpoint,
        'https://example.com/v1/chat/completions',
      );
      expect(
        channel('https://example.com/v1/chat/completions/').chatEndpoint,
        'https://example.com/v1/chat/completions',
      );
      expect(
        channel('http://192.168.1.3:8000/v1/').chatEndpoint,
        'http://192.168.1.3:8000/v1/chat/completions',
      );
    });

    test('keeps the api key out of persisted channel json', () {
      const channel = ModelChannel(
        id: 'x',
        name: 'X',
        baseUrl: 'https://example.com/v1',
        model: 'm',
        apiKey: 'secret',
      );
      final map = channel.toJson();
      expect(map.containsKey('apiKey'), isFalse);
      expect(jsonEncode(map), isNot(contains('secret')));
    });

    test('persists reasoning effort and drops invalid values', () {
      const channel = ModelChannel(
        id: 'x',
        name: 'X',
        baseUrl: 'https://example.com/v1',
        model: 'm',
        reasoningEffort: 'low',
      );
      final decoded = ModelChannel.fromJson(
        Map<String, Object?>.from(jsonDecode(jsonEncode(channel.toJson())) as Map),
      );
      expect(decoded.reasoningEffort, 'low');
      expect(
        ModelChannel.fromJson({
          'id': 'x',
          'name': 'X',
          'baseUrl': 'https://example.com/v1',
          'model': 'm',
          'reasoningEffort': 'off',
        }).reasoningEffort,
        'off',
      );
      expect(
        ModelChannel.fromJson({
          'id': 'x',
          'name': 'X',
          'baseUrl': 'https://example.com/v1',
          'model': 'm',
          'reasoningEffort': 'extreme',
        }).reasoningEffort,
        isNull,
      );
    });
  });

  group('format', () {
    test('formats session times relative to now', () {
      final now = DateTime(2026, 12, 14, 21, 30);
      expect(formatSessionTime(DateTime(2026, 12, 14, 8, 5), now: now), '今天 08:05');
      expect(formatSessionTime(DateTime(2026, 12, 13, 23, 59), now: now), '昨天 23:59');
      expect(formatSessionTime(DateTime(2026, 11, 30, 9, 7), now: now), '11月30日 09:07');
      expect(formatSessionTime(DateTime(2025, 1, 2, 3, 4), now: now), '2025年1月2日 03:04');
    });
  });

  test('maps legacy prompt kinds to task names', () {
    expect(promptNameFromLegacyKind('generic'), '解答题目');
    expect(promptNameFromLegacyKind('ocr'), '识别文字');
    expect(promptNameFromLegacyKind('unknown'), '解答题目');
  });

  test('renames legacy task name to 解答题目', () {
    final session = Session.fromJson({
      'id': 's1',
      'createdAt': '2026-12-14T21:00:00.000',
      'promptName': '解读题目',
      'prompt': kSolvePrompt,
    });
    expect(session.promptName, '解答题目');
  });

  test('reads legacy sessions that stored promptKind', () {
    final session = Session.fromJson({
      'id': 's1',
      'createdAt': '2026-12-14T21:00:00.000',
      'promptKind': 'ocr',
      'prompt': kOcrPrompt,
    });
    expect(session.promptName, '识别文字');
  });

  test('round-trips session data', () {
    final session = Session(
      id: 's1',
      createdAt: DateTime(2026, 12, 14, 21, 0),
      promptName: '自定义',
      prompt: '只写答案',
    );
    session.shots.add(Shot(
      id: 'a',
      createdAt: DateTime(2026, 12, 14, 21, 1),
      imageFile: 'a.jpg',
      status: ShotStatus.pending,
    ));
    final decoded = Session.fromJson(
      Map<String, Object?>.from(jsonDecode(jsonEncode(session.toJson())) as Map),
    );
    expect(decoded.id, 's1');
    expect(decoded.promptName, '自定义');
    expect(decoded.prompt, '只写答案');
    expect(decoded.shots.single.id, 'a');
    expect(decoded.shots.single.imageFile, 'a.jpg');
    expect(decoded.shots.single.status, ShotStatus.pending);
  });
}
