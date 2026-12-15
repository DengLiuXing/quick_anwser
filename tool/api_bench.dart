import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import 'package:quick_answer/models.dart';

const String _imageDir =
    r'C:\Users\Acer\AppData\Local\CodeBuddyExtension\Data\355d16b7-fd64-498d-a4bf-8a8d56bc2538\VSCode\355d16b7-fd64-498d-a4bf-8a8d56bc2538\history\6aaa0469519c0f9668ca7a875685454b\c586f4dd804c409680cc9580a3eecb0f\assets';

const List<String> _imageNames = [
  'IMG_20261215_122411.4170a3575f.jpg',
  'IMG_20261215_122416.b89d9a362b.jpg',
  'IMG_20261215_122420.35263f0978.jpg',
];

const String _baseUrl = 'https://api.deepseek.com';
const String _model = 'deepseek-flash';
const String _effort = 'low';

final Map<String, String> _prompts = {
  'ocr': kOcrPrompt,
  'translate': kTranslatePrompt,
  'solve': kSolvePrompt,
};

/// 与 lib/image_processor.dart 中上传图处理保持一致：最长边 1280、JPEG 85。
Uint8List _processUpload(Uint8List captured) {
  final decoded = img.decodeImage(captured);
  if (decoded == null) throw const FormatException('无法解码图片');
  final oriented = img.bakeOrientation(decoded);
  final portrait = oriented.height >= oriented.width;
  final longSide = portrait ? oriented.height : oriented.width;
  final output = longSide <= 1280
      ? oriented
      : portrait
          ? img.copyResize(oriented, height: 1280, interpolation: img.Interpolation.linear)
          : img.copyResize(oriented, width: 1280, interpolation: img.Interpolation.linear);
  return img.encodeJpg(output, quality: 85);
}

String _loadKey() {
  final envKey = Platform.environment['DEEPSEEK_API_KEY']?.trim();
  if (envKey != null && envKey.isNotEmpty) return envKey;
  const keyFile = r'C:\Users\Acer\daily\coding\andorid\quick-anwser\.bench_key';
  final file = File(keyFile);
  if (file.existsSync()) {
    final value = file.readAsStringSync().trim();
    if (value.isNotEmpty) return value;
  }
  stderr.writeln('缺少 API Key：请设置环境变量 DEEPSEEK_API_KEY，或写入 $keyFile');
  exit(2);
}

Future<void> main(List<String> args) async {
  final key = _loadKey();
  final only = args.isEmpty ? null : args.first;

  final uploads = <String, Uint8List>{};
  for (final name in _imageNames) {
    final raw = File('$_imageDir\\$name').readAsBytesSync();
    uploads[name] = _processUpload(raw);
    final image = img.decodeImage(uploads[name]!);
    stdout.writeln(
      '[预处理] $name 原始 ${(raw.length / 1024).toStringAsFixed(0)}KB -> '
      '上传 ${(uploads[name]!.length / 1024).toStringAsFixed(0)}KB '
      '(${image?.width}x${image?.height})',
    );
  }
  stdout.writeln('');

  final client = http.Client();
  final uri = Uri.parse('$_baseUrl/chat/completions');
  try {
    for (final entry in _prompts.entries) {
      if (only != null && entry.key != only) continue;
      final results = <int>[];
      for (var i = 0; i < _imageNames.length; i++) {
        final name = _imageNames[i];
        final bytes = uploads[name]!;
        final prepareWatch = Stopwatch()..start();
        final dataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        final body = jsonEncode({
          'model': _model,
          'reasoning_effort': _effort,
          'messages': [
            {
              'role': 'user',
              'content': [
                {'type': 'text', 'text': entry.value},
                {
                  'type': 'image_url',
                  'image_url': {'url': dataUrl, 'detail': 'high'},
                },
              ],
            },
          ],
          'stream': false,
        });
        prepareWatch.stop();

        final watch = Stopwatch()..start();
        final response = await client
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $key',
              },
              body: body,
            )
            .timeout(const Duration(seconds: 120));
        watch.stop();

        final totalMs = watch.elapsedMilliseconds;
        if (response.statusCode != 200) {
          stdout.writeln(
            '[${entry.key} #${i + 1}] HTTP ${response.statusCode} $totalMs ms: '
            '${utf8.decode(response.bodyBytes, allowMalformed: true).substring(0, 200)}',
          );
          continue;
        }
        final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        final message = (decoded['choices'] as List).first['message'] as Map<String, dynamic>;
        final content = (message['content'] as String?)?.trim() ?? '';
        final reasoning = (message['reasoning_content'] as String?)?.trim() ?? '';
        final usage = decoded['usage'] as Map<String, dynamic>?;
        final reasoningTokens = usage?['completion_tokens_details']?['reasoning_tokens'];
        results.add(totalMs);
        final preview = content.replaceAll(RegExp(r'\s+'), ' ');
        stdout.writeln(
          '[${entry.key} #${i + 1}] ${(totalMs / 1000).toStringAsFixed(2)}s '
          '(请求体构建 ${prepareWatch.elapsedMilliseconds}ms) '
          '回答 ${content.length}字 思考 ${reasoning.length}字 '
          'tokens ${usage?['total_tokens']} (完成 ${usage?['completion_tokens']}, 思考 $reasoningTokens) '
          '| ${preview.length > 70 ? '${preview.substring(0, 70)}…' : preview}',
        );
      }
      if (results.isNotEmpty) {
        results.sort();
        final avg = results.reduce((a, b) => a + b) / results.length;
        stdout.writeln(
          '==> ${entry.key}: n=${results.length} 平均 ${(avg / 1000).toStringAsFixed(2)}s '
          '最快 ${(results.first / 1000).toStringAsFixed(2)}s '
          '最慢 ${(results.last / 1000).toStringAsFixed(2)}s\n',
        );
      }
    }
  } finally {
    client.close();
  }
}
