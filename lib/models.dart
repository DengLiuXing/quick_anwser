import 'prompt_tasks.dart';

export 'prompt_tasks.dart';

const String kAppName = '拍立答';

class ModelChannel {
  const ModelChannel({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.model,
    this.apiKey,
    this.reasoningEffort,
  });

  final String id;
  final String name;
  final String baseUrl;
  final String model;
  final String? apiKey;
  final String? reasoningEffort;

  ModelChannel copyWith({
    String? name,
    String? baseUrl,
    String? model,
    String? apiKey,
    String? reasoningEffort,
  }) {
    return ModelChannel(
      id: id,
      name: name ?? this.name,
      baseUrl: baseUrl ?? this.baseUrl,
      model: model ?? this.model,
      apiKey: apiKey ?? this.apiKey,
      reasoningEffort: reasoningEffort ?? this.reasoningEffort,
    );
  }

  String get chatEndpoint {
    var base = baseUrl.trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    return base.endsWith('/chat/completions') ? base : '$base/chat/completions';
  }

  Uri get chatUri => Uri.parse(chatEndpoint);

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'baseUrl': baseUrl,
        'model': model,
        if (reasoningEffort != null) 'reasoningEffort': reasoningEffort,
      };

  factory ModelChannel.fromJson(Map<String, Object?> json) {
    return ModelChannel(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      baseUrl: (json['baseUrl'] as String?) ?? '',
      model: (json['model'] as String?) ?? '',
      reasoningEffort: switch (json['reasoningEffort']) {
        'off' => 'off',
        'low' => 'low',
        'medium' => 'medium',
        'high' => 'high',
        _ => null,
      },
    );
  }
}

enum ShotStatus { pending, done, error }

class Shot {
  Shot({
    required this.id,
    required this.createdAt,
    required this.imageFile,
    required this.status,
    this.answer,
    this.error,
  });

  final String id;
  final DateTime createdAt;
  String imageFile;
  ShotStatus status;
  String? answer;
  String? error;

  Map<String, Object?> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'imageFile': imageFile,
        'status': status.name,
        'answer': answer,
        'error': error,
      };

  factory Shot.fromJson(Map<String, Object?> json) {
    final status = switch (json['status']) {
      'done' => ShotStatus.done,
      'error' => ShotStatus.error,
      _ => ShotStatus.pending,
    };
    final rawImage = json['imageFile'];
    final rawThumb = json['thumbFile'];
    final imageFile = rawImage is String && rawImage.isNotEmpty
        ? rawImage
        : (rawThumb is String ? rawThumb : '');
    return Shot(
      id: (json['id'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ?? DateTime.now(),
      imageFile: imageFile,
      status: status,
      answer: json['answer'] as String?,
      error: json['error'] as String?,
    );
  }
}

class Session {
  Session({
    required this.id,
    required this.createdAt,
    required this.promptName,
    required this.prompt,
    List<Shot>? shots,
  }) : shots = shots ?? [];

  final String id;
  final DateTime createdAt;
  final String promptName;
  final String prompt;
  final List<Shot> shots;

  Map<String, Object?> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'promptName': promptName,
        'prompt': prompt,
        'shots': [for (final shot in shots) shot.toJson()],
      };

  factory Session.fromJson(Map<String, Object?> json) {
    final shots = <Shot>[];
    final rawShots = json['shots'];
    if (rawShots is List) {
      for (final item in rawShots) {
        if (item is Map) {
          shots.add(Shot.fromJson(Map<String, Object?>.from(item)));
        }
      }
    }
    var rawName = (json['promptName'] as String?)?.trim() ?? '';
    if (rawName == '解读题目') rawName = '解答题目';
    return Session(
      id: (json['id'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ?? DateTime.now(),
      promptName: rawName.isEmpty ? promptNameFromLegacyKind(json['promptKind']) : rawName,
      prompt: (json['prompt'] as String?) ?? kSolvePrompt,
      shots: shots,
    );
  }
}
