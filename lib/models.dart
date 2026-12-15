const String kAppName = '拍立答';

const String kTranslatePrompt = '''你是一个即拍即译的多模态翻译助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请识别图片中的文字，并直接给出中文翻译（原文已是中文时翻译成英文）；保留原有段落和换行，不要解释翻译过程，不要输出与翻译无关的寒暄。若图片中没有可识别的文字或看不清，请直接说明。''';

const String kOcrPrompt = '''你是一个即拍即识别的文字提取助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请完整识别图片中的全部文字，按原有阅读顺序和段落输出，保留标点与换行；不要翻译，不要总结，不要补充原文没有的内容，不要输出与文字提取无关的寒暄。若图片中没有可识别的文字或看不清，请直接说明。''';

const String kSolvePrompt = '''你是一个即拍即答的多模态解题助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请先仔细识别图片中的题目，然后直接给出解答：计算类给出最终结果并简要说明关键步骤，简答类给出结论和必要理由；不要复述题目，不要输出与解题无关的寒暄。若图片中没有可识别的题目或看不清，请直接说明。''';

enum PromptKind {
  translate('translate', '翻译'),
  ocr('ocr', '识别文字'),
  solve('solve', '解读题目'),
  custom('custom', '自定义');

  const PromptKind(this.value, this.label);

  final String value;
  final String label;

  bool get isPreset => this != PromptKind.custom;

  String get presetPrompt => switch (this) {
        PromptKind.translate => kTranslatePrompt,
        PromptKind.ocr => kOcrPrompt,
        PromptKind.solve => kSolvePrompt,
        PromptKind.custom => '',
      };
}

PromptKind promptKindFromJson(Object? value) {
  if (value == 'generic') return PromptKind.solve;
  for (final kind in PromptKind.values) {
    if (kind.value == value) return kind;
  }
  return PromptKind.solve;
}

class PromptChoice {
  const PromptChoice({required this.kind, required this.prompt});

  final PromptKind kind;
  final String prompt;

  static const translate = PromptChoice(kind: PromptKind.translate, prompt: kTranslatePrompt);
  static const ocr = PromptChoice(kind: PromptKind.ocr, prompt: kOcrPrompt);
  static const solve = PromptChoice(kind: PromptKind.solve, prompt: kSolvePrompt);
}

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
    required this.thumbFile,
    required this.status,
    this.answer,
    this.error,
  });

  final String id;
  final DateTime createdAt;
  final String thumbFile;
  ShotStatus status;
  String? answer;
  String? error;

  Map<String, Object?> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'thumbFile': thumbFile,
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
    return Shot(
      id: (json['id'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ?? DateTime.now(),
      thumbFile: (json['thumbFile'] as String?) ?? '',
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
    required this.promptKind,
    required this.prompt,
    List<Shot>? shots,
  }) : shots = shots ?? [];

  final String id;
  final DateTime createdAt;
  final PromptKind promptKind;
  final String prompt;
  final List<Shot> shots;

  Map<String, Object?> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'promptKind': promptKind.value,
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
    return Session(
      id: (json['id'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ?? DateTime.now(),
      promptKind: promptKindFromJson(json['promptKind']),
      prompt: (json['prompt'] as String?) ?? kSolvePrompt,
      shots: shots,
    );
  }
}
