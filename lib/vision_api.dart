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
    void Function(String chunk)? onDelta,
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
    'stream': true,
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
    void Function(String chunk)? onDelta,
  }) async {
    final startedAt = DateTime.now();
    try {
      final answer = await _request(
        channel: channel,
        prompt: prompt,
        imageBytes: imageBytes,
        onDelta: onDelta,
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
    } catch (error) {
      final wrapped = VisionApiException('请求失败：$error');
      _record(
        startedAt: startedAt,
        channel: channel,
        prompt: prompt,
        imageBytes: imageBytes,
        answerChars: 0,
        reasoningChars: 0,
        error: wrapped.message,
      );
      throw wrapped;
    }
  }

  Future<_ApiAnswer> _request({
    required ModelChannel channel,
    required String prompt,
    required Uint8List imageBytes,
    void Function(String chunk)? onDelta,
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
    final request = http.Request('POST', uri)
      ..headers.addAll({
        'Content-Type': 'application/json',
        'Accept': 'text/event-stream',
        if (key.isNotEmpty) 'Authorization': 'Bearer $key',
      })
      ..bodyBytes = utf8.encode(jsonEncode(buildVisionRequest(
        channel: channel,
        prompt: prompt,
        imageBytes: imageBytes,
      )));
    try {
      final response = await _client.send(request).timeout(timeout);
      final contentType = response.headers['content-type']?.toLowerCase() ?? '';
      if (contentType.contains('application/json') ||
          response.statusCode < 200 ||
          response.statusCode >= 300) {
        final raw = await _readBody(response);
        return _parseResponseBody(response.statusCode, raw);
      }
      return await _parseStream(response, onDelta: onDelta);
    } on VisionApiException {
      rethrow;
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
  }

  Future<String> _readBody(http.StreamedResponse response) async {
    final bytes = await response.stream.toBytes().timeout(timeout);
    return utf8.decode(bytes, allowMalformed: true);
  }

  Future<_ApiAnswer> _parseStream(
    http.StreamedResponse response, {
    void Function(String chunk)? onDelta,
  }) async {
    final answer = StringBuffer();
    final rawFallback = StringBuffer();
    var sawData = false;
    var reasoningChars = 0;
    String? refusal;
    final lines = response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(timeout);
    await for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      if (!trimmed.startsWith('data:')) {
        if (!sawData) rawFallback.writeln(line);
        continue;
      }
      sawData = true;
      final payload = trimmed.substring(5).trim();
      if (payload.isEmpty) continue;
      if (payload == '[DONE]') break;
      final Object? decoded;
      try {
        decoded = jsonDecode(payload);
      } on FormatException {
        throw const VisionApiException('服务器返回了无法解析的响应');
      }
      if (decoded is! Map) continue;
      final error = _extractErrorMessage(decoded);
      if (error != null && decoded['choices'] is! List) {
        throw VisionApiException('模型返回错误：$error');
      }
      final choices = decoded['choices'];
      if (choices is! List || choices.isEmpty) continue;
      final first = choices.first;
      if (first is! Map) continue;
      final delta = first['delta'];
      final message = first['message'];
      final part = delta is Map ? delta : (message is Map ? message : null);
      if (part == null) continue;
      final text = _extractContentText(part['content']);
      if (text != null && text.isNotEmpty) {
        answer.write(text);
        onDelta?.call(text);
      }
      final chunkRefusal = part['refusal'];
      if (chunkRefusal is String && chunkRefusal.trim().isNotEmpty) {
        refusal = chunkRefusal.trim();
      }
      reasoningChars += _reasoningLength(part);
    }
    final fallback = rawFallback.toString().trim();
    if (!sawData && fallback.isNotEmpty) {
      return _parseResponseBody(200, fallback);
    }
    final trimmed = answer.toString().trim();
    if (trimmed.isEmpty) {
      if (refusal != null) throw VisionApiException('模型拒绝回答：$refusal');
      throw const VisionApiException('模型返回了空答案');
    }
    return _ApiAnswer(trimmed, reasoningChars);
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

_ApiAnswer _parseResponseBody(int status, String raw) {
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    decoded = null;
  }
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
  final text = _extractContentText(message['content']);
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

String? _extractContentText(Object? content) {
  if (content is String) return content;
  if (content is List) {
    final buffer = StringBuffer();
    for (final part in content) {
      if (part is Map && part['text'] is String) buffer.write(part['text']);
    }
    return buffer.toString();
  }
  return null;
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
