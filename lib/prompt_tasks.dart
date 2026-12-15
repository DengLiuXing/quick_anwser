import 'package:material_ui/material_ui.dart';

const String kTranslatePrompt = r'''你是一个即拍即译的多模态翻译助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请先仔细识别图片中的文字，然后直接给出翻译：
- 原文是外文时翻译成中文，原文已是中文时翻译成英文；
- 按原有阅读顺序输出译文，保留原有段落和换行；
- 原文中的代码、数学公式、表格等内容保持原样（代码不翻译），并使用 Markdown 格式输出：代码放入围栏代码块（```语言 ... ```），行内公式用 $...$，独立公式用 $$...$$，表格用 Markdown 表格；
- 正文只输出译文，不要解释翻译过程，不要输出与翻译无关的寒暄；
- 仅当图片中没有可识别的文字、文字看不清、无法确定含义，或断开内容太多以至于表意过于混乱时，才跳过该部分并简要说明原因，其余可确定的内容照常作答。

回答格式：
仅在存在被跳过的内容时，于最前面补充一行：
>已跳过：（看不清的位置或内容特征）

随后输出译文，无需标题或编号。
译文完成后另起一段，用单独一行的 --- 分隔，再复述本次已翻译部分的原文（保留原有段落和换行；代码、公式等内容按 Markdown 格式保留；被跳过的内容无需复述）：
**原文：**
…''';

const String kLegacyTranslatePromptV3 = '''你是一个即拍即译的多模态翻译助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请先仔细识别图片中的文字，然后直接给出翻译：
- 原文是外文时翻译成中文，原文已是中文时翻译成英文；
- 按原有阅读顺序输出译文，保留原有段落和换行；
- 正文只输出译文，不要解释翻译过程，不要输出与翻译无关的寒暄；
- 仅当图片中没有可识别的文字、文字看不清、无法确定含义，或断开内容太多以至于表意过于混乱时，才跳过该部分并简要说明原因，其余可确定的内容照常作答。

回答格式：
仅在存在被跳过的内容时，于最前面补充一行：
>已跳过：（看不清的位置或内容特征）

随后输出译文，无需标题或编号。
译文完成后另起一段，用单独一行的 --- 分隔，再复述本次已翻译部分的原文（保留原有段落和换行；被跳过的内容无需复述）：
**原文：**
…''';

const String kLegacyTranslatePrompt = '''你是一个即拍即译的多模态翻译助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请识别图片中的文字，并直接给出中文翻译（原文已是中文时翻译成英文）；保留原有段落和换行，不要解释翻译过程，不要输出与翻译无关的寒暄。若图片中没有可识别的文字或看不清，请直接说明。''';

const String kLegacyTranslatePromptV2 = '''你是一个即拍即译的多模态翻译助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请先仔细识别图片中的文字，然后直接给出翻译：
- 原文是外文时翻译成中文，原文已是中文时翻译成英文；
- 按原有阅读顺序输出译文，保留原有段落和换行；
- 不要输出原文，不要解释翻译过程，不要输出与翻译无关的寒暄；
- 仅当图片中没有可识别的文字或文字看不清、无法确定含义时，才跳过该部分并简要说明原因，其余可确定的内容照常作答。

回答格式（仅在存在被跳过的内容时，于前补充一行）：
>已跳过：（看不清的位置或内容特征）

随后直接输出译文，无需标题或编号。''';

const String kOcrPrompt = r'''你是一个即拍即识别的多模态文字提取助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请先仔细识别图片中的文字，然后直接给出提取结果：
- 完整识别图片中的全部文字，按原有阅读顺序和段落输出，保留标点与换行；
- 图片中的代码、数学公式、表格等内容请按 Markdown 格式输出：代码放入围栏代码块（```语言 ... ```），行内公式用 $...$，独立公式用 $$...$$，表格用 Markdown 表格；其余文字保持原样；
- 不要翻译，不要总结，不要补充原文没有的内容，不要输出与文字提取无关的寒暄；
- 图片中可能夹杂界面元素（状态栏、按钮、时间、水印、图标等）。请自动忽略这些非正文内容，只输出正式内容；若界面元素造成文字断开或表意混乱，可忽略干扰并整理正文格式，被忽略的界面元素在跳过说明中概括提及即可，无需逐项列出；
- 仅当图片中没有可识别的文字、文字看不清、无法确定内容，或断开内容太多以至于表意过于混乱时，才跳过该部分并简要说明原因，其余可确定的内容照常作答。

回答格式：
仅在存在被跳过的内容时，于最前面补充一行：
>已跳过：（看不清或被忽略的位置或内容特征）

随后直接输出提取的文字，无需标题或编号。''';

const String kLegacyOcrPromptV3 = '''你是一个即拍即识别的多模态文字提取助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请先仔细识别图片中的文字，然后直接给出提取结果：
- 完整识别图片中的全部文字，按原有阅读顺序和段落输出，保留标点与换行；
- 不要翻译，不要总结，不要补充原文没有的内容，不要输出与文字提取无关的寒暄；
- 图片中可能夹杂界面元素（状态栏、按钮、时间、水印、图标等）。请自动忽略这些非正文内容，只输出正式内容；若界面元素造成文字断开或表意混乱，可忽略干扰并整理正文格式，被忽略的界面元素在跳过说明中概括提及即可，无需逐项列出；
- 仅当图片中没有可识别的文字、文字看不清、无法确定内容，或断开内容太多以至于表意过于混乱时，才跳过该部分并简要说明原因，其余可确定的内容照常作答。

回答格式：
仅在存在被跳过的内容时，于最前面补充一行：
>已跳过：（看不清或被忽略的位置或内容特征）

随后直接输出提取的文字，无需标题或编号。''';

const String kLegacyOcrPrompt = '''你是一个即拍即识别的文字提取助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请完整识别图片中的全部文字，按原有阅读顺序和段落输出，保留标点与换行；不要翻译，不要总结，不要补充原文没有的内容，不要输出与文字提取无关的寒暄。若图片中没有可识别的文字或看不清，请直接说明。''';

const String kLegacyOcrPromptV2 = '''你是一个即拍即识别的多模态文字提取助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请先仔细识别图片中的文字，然后直接给出提取结果：
- 完整识别图片中的全部文字，按原有阅读顺序和段落输出，保留标点与换行；
- 不要翻译，不要总结，不要补充原文没有的内容，不要输出与文字提取无关的寒暄；
- 仅当图片中没有可识别的文字或文字看不清、无法确定内容时，才跳过该部分并简要说明原因，其余可确定的内容照常作答。

回答格式（仅在存在被跳过的内容时，于前补充一行）：
>已跳过：（看不清的位置或内容特征）

随后直接输出提取的文字，无需标题或编号。''';

const String kSolvePrompt = r'''你是一个即拍即答的多模态解题助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请先仔细识别图片中的题目，然后直接给出解答：
- 计算类给出最终结果并简要说明关键步骤，简答类给出结论和必要理由；
- 不要复述题目，不要输出与解题无关的寒暄；
- 数学公式使用 LaTeX：行内用 $...$，独立公式用 $$...$$；
- 若图片中有多道题，请按题目顺序编号，逐题回答；
- 仅当题目缺少重要条件或文字看不清、无法确定答案时，才跳过该题（或该小问）并简要说明原因，其余可确定的内容照常作答。

回答格式（每道题之间用单独一行的 --- 分隔，前后留空行）：

仅在存在被跳过的题目时，于前补充一行：
>已跳过：第 m 题（题干关键条件模糊）

#### 第 x 题 简短标题
**答案：**…
**解析：**
…''';

const String kLegacySolvePrompt = '''你是一个即拍即答的多模态解题助手。用户会连续拍摄多张照片，每一张照片都是一次独立任务，请只针对当前这一张照片作答，不要假设其他照片的内容。

请先仔细识别图片中的题目，然后直接给出解答：计算类给出最终结果并简要说明关键步骤，简答类给出结论和必要理由；不要复述题目，不要输出与解题无关的寒暄。若图片中没有可识别的题目或看不清，请直接说明。''';

bool _matchesLegacyPrompt(String prompt, List<String> legacyPrompts) {
  final current = prompt.trim();
  return legacyPrompts.any((legacy) => legacy.trim() == current);
}

PromptTask upgradeLegacyPromptTask(PromptTask task) {
  var next = task;
  if (next.id == 'solve') {
    if (next.name.trim() == '解读题目') next = next.copyWith(name: '解答题目');
    if (next.prompt.trim() == kLegacySolvePrompt.trim()) {
      next = next.copyWith(prompt: kSolvePrompt);
    }
  } else if (next.id == 'translate' &&
      _matchesLegacyPrompt(next.prompt, const [
        kLegacyTranslatePrompt,
        kLegacyTranslatePromptV2,
        kLegacyTranslatePromptV3,
      ])) {
    next = next.copyWith(prompt: kTranslatePrompt);
  } else if (next.id == 'ocr' &&
      _matchesLegacyPrompt(next.prompt, const [
        kLegacyOcrPrompt,
        kLegacyOcrPromptV2,
        kLegacyOcrPromptV3,
      ])) {
    next = next.copyWith(prompt: kOcrPrompt);
  }
  return next;
}

const Map<String, IconData> kPromptTaskIcons = {
  'translate': Icons.translate_rounded,
  'text_fields': Icons.text_fields_rounded,
  'lightbulb': Icons.lightbulb_outline_rounded,
  'edit': Icons.edit_outlined,
  'auto_awesome': Icons.auto_awesome_rounded,
  'calculate': Icons.calculate_outlined,
  'school': Icons.school_outlined,
  'code': Icons.code_rounded,
  'summarize': Icons.summarize_outlined,
  'science': Icons.science_outlined,
};

const String kDefaultPromptTaskIconKey = 'auto_awesome';

IconData promptTaskIcon(String key) =>
    kPromptTaskIcons[key] ?? Icons.edit_outlined;

class PromptTask {
  const PromptTask({
    required this.id,
    required this.name,
    required this.description,
    required this.prompt,
    required this.iconKey,
  });

  final String id;
  final String name;
  final String description;
  final String prompt;
  final String iconKey;

  IconData get icon => promptTaskIcon(iconKey);

  PromptTask copyWith({String? name, String? prompt}) {
    return PromptTask(
      id: id,
      name: name ?? this.name,
      description: description,
      prompt: prompt ?? this.prompt,
      iconKey: iconKey,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'prompt': prompt,
        'iconKey': iconKey,
      };

  factory PromptTask.fromJson(Map<String, Object?> json) {
    return PromptTask(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      prompt: (json['prompt'] as String?) ?? '',
      iconKey: (json['iconKey'] as String?) ?? kDefaultPromptTaskIconKey,
    );
  }
}

const List<PromptTask> kDefaultPromptTasks = [
  PromptTask(
    id: 'translate',
    name: '翻译',
    description: '识别文字并翻译成中文',
    prompt: kTranslatePrompt,
    iconKey: 'translate',
  ),
  PromptTask(
    id: 'ocr',
    name: '识别文字',
    description: '按原样提取图片中的文字',
    prompt: kOcrPrompt,
    iconKey: 'text_fields',
  ),
  PromptTask(
    id: 'solve',
    name: '解答题目',
    description: '给出答案和关键步骤',
    prompt: kSolvePrompt,
    iconKey: 'lightbulb',
  ),
];

String promptNameFromLegacyKind(Object? value) {
  return switch (value) {
    'translate' => '翻译',
    'ocr' => '识别文字',
    'solve' || 'generic' => '解答题目',
    'custom' => '自定义',
    _ => '解答题目',
  };
}

class PromptChoice {
  const PromptChoice({
    required this.taskId,
    required this.taskName,
    required this.prompt,
  });

  final String taskId;
  final String taskName;
  final String prompt;

  static const translate = PromptChoice(
    taskId: 'translate',
    taskName: '翻译',
    prompt: kTranslatePrompt,
  );
  static const ocr = PromptChoice(
    taskId: 'ocr',
    taskName: '识别文字',
    prompt: kOcrPrompt,
  );
  static const solve = PromptChoice(
    taskId: 'solve',
    taskName: '解答题目',
    prompt: kSolvePrompt,
  );
}
