import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'api_log.dart';
import 'models.dart';

abstract interface class VisionApi {
  Future<String> ask({
    required ModelChannel channel,
    required String prompt,
    required Uint8List imageBytes,
  });
}

class VisionApiException implements Exception {
  const VisionApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

Map<String, Object?> buildVisionRequest({
  required ModelChannel channel,
  required String prompt,
  required Uint8List imageBytes,
}) {
  final effort = channel.reasoningEffort;
  return {
    'model': channel.model,
    if (effort == 'off') 'thinking': const {'type': 'disabled'},
    if (effort == 'low' || effort == 'medium' || effort == 'high') 'reasoning_effort': effort,
    'messages': [
      {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': prompt},
          {
            'type': 'image_url',
            'image_url': {
              'url': 'data:image/jpeg;base64,${base64Encode(imageBytes)}',
              'detail': 'high',
            },
          },
        ],
      },
    ],
    'stream': false,
  };
}

class OpenAiVisionClient implements VisionApi {
  OpenAiVisionClient({http.Client? client, this.log}) : _client = client ?? http.Client();

  final http.Client _client;
  final ApiLogStore? log;

  static const Duration timeout = Duration(seconds: 120);

  @override
  Future<String> ask({
    required ModelChannel channel,
    required String prompt,
    required Uint8List imageBytes,
  }) async {
    final startedAt = DateTime.now();
    try {
      final answer = await _request(
        channel: channel,
        prompt: prompt,
        imageBytes: imageBytes,
      );
      _record(
        startedAt: startedAt,
        channel: channel,
        prompt: prompt,
        imageBytes: imageBytes,
        answerChars: answer.text.length,
        reasoningChars: answer.reasoningChars,
        error: null,
      );
      return answer.text;
    } on VisionApiException catch (error) {
      _record(
        startedAt: startedAt,
        channel: channel,
        prompt: prompt,
        imageBytes: imageBytes,
        answerChars: 0,
        reasoningChars: 0,
        error: error.message,
      );
      rethrow;
    }
  }

  Future<_ApiAnswer> _request({
    required ModelChannel channel,
    required String prompt,
    required Uint8List imageBytes,
  }) async {
    final Uri uri;
    try {
      uri = channel.chatUri;
    } on FormatException {
      throw const VisionApiException('接口地址格式不正确');
    }
    if (!uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
      throw const VisionApiException('接口地址需以 http:// 或 https:// 开头');
    }
    final key = (channel.apiKey ?? '').trim();
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (key.isNotEmpty) 'Authorization': 'Bearer $key',
    };
    final body = jsonEncode(buildVisionRequest(
      channel: channel,
      prompt: prompt,
      imageBytes: imageBytes,
    ));
    final http.Response response;
    try {
      response = await _client.post(uri, headers: headers, body: body).timeout(timeout);
    } on TimeoutException {
      throw const VisionApiException('请求超时，请检查网络或稍后重试');
    } on HandshakeException {
      throw const VisionApiException('安全连接失败，请检查网络或证书');
    } on SocketException {
      throw const VisionApiException('无法连接服务器，请检查网络和接口地址');
    } on http.ClientException catch (error) {
      throw VisionApiException('网络请求失败：${error.message}');
    } catch (error) {
      throw VisionApiException('请求失败：$error');
    }
    return _parseResponse(response);
  }

  void _record({
    required DateTime startedAt,
    required ModelChannel channel,
    required String prompt,
    required Uint8List imageBytes,
    required int answerChars,
    required int reasoningChars,
    required String? error,
  }) {
    log?.add(ApiLogEntry(
      startedAt: startedAt,
      finishedAt: DateTime.now(),
      model: channel.model,
      effort: channel.reasoningEffort,
      promptChars: prompt.length,
      imageBytes: imageBytes.length,
      answerChars: answerChars,
      reasoningChars: reasoningChars,
      error: error,
    ));
  }
}

class _ApiAnswer {
  const _ApiAnswer(this.text, this.reasoningChars);

  final String text;
  final int reasoningChars;
}

_ApiAnswer _parseResponse(http.Response response) {
  final raw = utf8.decode(response.bodyBytes, allowMalformed: true);
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    decoded = null;
  }
  final status = response.statusCode;
  if (status < 200 || status >= 300) {
    final detail = _extractErrorMessage(decoded) ?? _shorten(raw.trim());
    final suffix = detail.isEmpty ? '' : '：$detail';
    if (status == 401) throw VisionApiException('API Key 无效或未授权（401）$suffix');
    if (status == 402) throw VisionApiException('账户余额不足（402）$suffix');
    if (status == 403) throw VisionApiException('没有访问权限（403）$suffix');
    if (status == 404) throw VisionApiException('接口或模型不存在（404）$suffix');
    if (status == 413) throw VisionApiException('图片过大（413）$suffix');
    if (status == 429) throw VisionApiException('请求过于频繁或额度不足（429）$suffix');
    if (status >= 500) throw VisionApiException('模型服务暂时不可用（HTTP $status）$suffix');
    throw VisionApiException('请求失败（HTTP $status）$suffix');
  }
  if (decoded is! Map) {
    throw const VisionApiException('服务器返回了无法解析的响应');
  }
  final choices = decoded['choices'];
  if (choices is! List || choices.isEmpty) {
    final detail = _extractErrorMessage(decoded) ?? '服务器未返回答案';
    throw VisionApiException('模型没有返回答案：$detail');
  }
  final first = choices.first;
  final message = first is Map ? first['message'] : null;
  if (message is! Map) {
    throw const VisionApiException('服务器返回了无法解析的响应');
  }
  final content = message['content'];
  String? text;
  if (content is String) {
    text = content;
  } else if (content is List) {
    final buffer = StringBuffer();
    for (final part in content) {
      if (part is Map && part['text'] is String) buffer.write(part['text']);
    }
    text = buffer.toString();
  }
  final trimmed = text?.trim() ?? '';
  if (trimmed.isEmpty) {
    final refusal = message['refusal'];
    if (refusal is String && refusal.trim().isNotEmpty) {
      throw VisionApiException('模型拒绝回答：${refusal.trim()}');
    }
    throw const VisionApiException('模型返回了空答案');
  }
  return _ApiAnswer(trimmed, _reasoningLength(message));
}

int _reasoningLength(Map message) {
  for (final key in const ['reasoning_content', 'reasoning']) {
    final value = message[key];
    if (value is String) return value.trim().length;
    if (value is List) {
      var total = 0;
      for (final part in value) {
        if (part is Map && part['text'] is String) {
          total += (part['text'] as String).trim().length;
        }
      }
      return total;
    }
  }
  return 0;
}

String? _extractErrorMessage(Object? decoded) {
  if (decoded is! Map) return null;
  final error = decoded['error'];
  String? message;
  if (error is Map && error['message'] is String) {
    message = error['message'] as String;
  } else if (error is String) {
    message = error;
  } else if (decoded['message'] is String) {
    message = decoded['message'] as String;
  }
  final trimmed = message?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}

String _shorten(String text) {
  if (text.length <= 200) return text;
  return '${text.substring(0, 200)}…';
}
