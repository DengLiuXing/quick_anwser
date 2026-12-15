import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quick_answer/api_log.dart';
import 'package:quick_answer/models.dart';
import 'package:quick_answer/vision_api.dart';

void main() {
  const channel = ModelChannel(
    id: 'c',
    name: 'C',
    baseUrl: 'https://example.com/v1/',
    model: 'vision-model',
  );

  test('builds an OpenAI-compatible multimodal chat request', () {
    final request = buildVisionRequest(
      channel: channel,
      prompt: '只回答数字',
      imageBytes: Uint8List.fromList([1, 2, 3]),
    );
    expect(request['model'], 'vision-model');
    expect(request['stream'], true);
    expect(request.containsKey('reasoning_effort'), isFalse);

    final fastRequest = buildVisionRequest(
      channel: channel.copyWith(reasoningEffort: 'low'),
      prompt: '只回答数字',
      imageBytes: Uint8List.fromList([1, 2, 3]),
    );
    expect(fastRequest['reasoning_effort'], 'low');

    final offRequest = buildVisionRequest(
      channel: channel.copyWith(reasoningEffort: 'off'),
      prompt: '只回答数字',
      imageBytes: Uint8List.fromList([1, 2, 3]),
    );
    expect(offRequest['thinking'], {'type': 'disabled'});
    expect(offRequest.containsKey('reasoning_effort'), isFalse);
    final messages = request['messages'] as List;
    final message = messages.single as Map;
    expect(message['role'], 'user');
    final content = message['content'] as List;
    expect(content.first, {'type': 'text', 'text': '只回答数字'});
    final image = content.last as Map;
    expect(image['type'], 'image_url');
    final imageUrl = image['image_url'] as Map;
    expect(imageUrl['detail'], 'high');
    expect(imageUrl['url'], 'data:image/jpeg;base64,${base64Encode([1, 2, 3])}');
  });

  test('posts to chat/completions with bearer token and parses the answer', () async {
    late http.Request captured;
    final client = OpenAiVisionClient(
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': '  42  '},
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final answer = await client.ask(
      channel: channel.copyWith(apiKey: 'sk-test'),
      prompt: '题目',
      imageBytes: Uint8List.fromList([7]),
    );

    expect(answer, '42');
    expect(captured.url.toString(), 'https://example.com/v1/chat/completions');
    expect(captured.headers['Authorization'], 'Bearer sk-test');
    expect(captured.headers['Content-Type'], 'application/json');
    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    final content = body['messages'][0]['content'] as List;
    final imageUrl = content[1]['image_url'] as Map;
    expect((imageUrl['url'] as String).startsWith('data:image/jpeg;base64,'), isTrue);
  });

  test('omits the Authorization header for keyless channels', () async {
    late http.Request captured;
    final client = OpenAiVisionClient(
      client: MockClient((request) async {
        captured = request;
        return http.Response('{"choices":[{"message":{"content":"ok"}}]}', 200);
      }),
    );

    await client.ask(channel: channel, prompt: 'p', imageBytes: Uint8List.fromList([1]));

    expect(captured.headers.containsKey('Authorization'), isFalse);
  });

  test('turns API errors into readable VisionApiException messages', () async {
    final client = OpenAiVisionClient(
      client: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'error': {'message': 'Invalid API key'},
          }),
          401,
        );
      }),
    );

    await expectLater(
      client.ask(channel: channel, prompt: 'p', imageBytes: Uint8List.fromList([1])),
      throwsA(
        isA<VisionApiException>()
            .having((error) => error.message, 'message', contains('API Key 无效或未授权（401）'))
            .having((error) => error.message, 'message', contains('Invalid API key')),
      ),
    );
  });

  test('supports content parts and rejects empty answers', () async {
    final partsClient = OpenAiVisionClient(
      client: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': [
                    {'type': 'text', 'text': '第一'},
                    {'type': 'text', 'text': '第二'},
                  ],
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    expect(
      await partsClient.ask(channel: channel, prompt: 'p', imageBytes: Uint8List.fromList([1])),
      '第一第二',
    );

    final emptyClient = OpenAiVisionClient(
      client: MockClient((request) async {
        return http.Response('{"choices":[{"message":{"content":"   "}}]}', 200);
      }),
    );
    await expectLater(
      emptyClient.ask(channel: channel, prompt: 'p', imageBytes: Uint8List.fromList([1])),
      throwsA(
        isA<VisionApiException>().having((error) => error.message, 'message', contains('模型返回了空答案')),
      ),
    );
  });

  test('streams SSE deltas incrementally and records reasoning length', () async {
    final log = ApiLogStore();
    final sse = [
      'data: {"choices":[{"delta":{"reasoning_content":"思考"}}]}',
      '',
      'data: {"choices":[{"delta":{"content":"第一"}}]}',
      '',
      'data: {"choices":[{"delta":{"content":"第二"}}]}',
      '',
      'data: [DONE]',
      '',
    ].join('\n');
    final client = OpenAiVisionClient(
      log: log,
      client: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['stream'], true);
        return http.Response(
          sse,
          200,
          headers: {'content-type': 'text/event-stream; charset=utf-8'},
        );
      }),
    );

    final chunks = <String>[];
    final answer = await client.ask(
      channel: channel,
      prompt: '题目',
      imageBytes: Uint8List.fromList([1]),
      onDelta: chunks.add,
    );

    expect(answer, '第一第二');
    expect(chunks, ['第一', '第二']);
    final entry = log.entries.single;
    expect(entry.ok, isTrue);
    expect(entry.answerChars, 4);
    expect(entry.reasoningChars, 2);
  });

  test('records request duration and reasoning length in the log', () async {
    final log = ApiLogStore();
    final client = OpenAiVisionClient(
      log: log,
      client: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': '42',
                  'reasoning_content': '需要考虑一下',
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    await client.ask(channel: channel, prompt: '题目', imageBytes: Uint8List.fromList([1, 2]));

    final entry = log.entries.single;
    expect(entry.ok, isTrue);
    expect(entry.answerChars, 2);
    expect(entry.reasoningChars, 6);
    expect(entry.imageBytes, 2);
    expect(entry.promptChars, 2);
    expect(entry.duration.inMilliseconds, greaterThanOrEqualTo(0));
  });

  test('rejects malformed endpoint urls', () async {
    final client = OpenAiVisionClient(client: MockClient((request) async => http.Response('', 200)));
    await expectLater(
      client.ask(
        channel: channel.copyWith(baseUrl: 'ftp://example.com'),
        prompt: 'p',
        imageBytes: Uint8List.fromList([1]),
      ),
      throwsA(isA<VisionApiException>()),
    );
  });
}
