import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:quick_answer/prompt_tasks.dart';
import 'package:quick_answer/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('auto opens the drawer by default and persists changes', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SettingsStore();
    await store.load();
    expect(store.autoOpenDrawer, isTrue);

    await store.setAutoOpenDrawer(false);
    expect(store.autoOpenDrawer, isFalse);

    final reloaded = SettingsStore();
    await reloaded.load();
    expect(reloaded.autoOpenDrawer, isFalse);
  });

  test('manages prompt tasks and persists them', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SettingsStore();
    await store.load();
    expect(store.promptTasks.map((task) => task.id), ['translate', 'ocr', 'solve']);

    await store.upsertPromptTask(const PromptTask(
      id: 'ocr',
      name: 'OCR',
      description: '提取图片文字',
      prompt: '提取图片文字',
      iconKey: 'text_fields',
    ));
    await store.upsertPromptTask(const PromptTask(
      id: 'table',
      name: '表格提取',
      description: '提取为 Markdown 表格',
      prompt: '请提取表格',
      iconKey: 'summarize',
    ));
    await store.deletePromptTask('translate');
    expect(store.promptTasks.map((task) => task.id), ['ocr', 'solve', 'table']);
    expect(store.promptTasks.first.name, 'OCR');

    final reloaded = SettingsStore();
    await reloaded.load();
    expect(reloaded.promptTasks.map((task) => task.id), ['ocr', 'solve', 'table']);
    expect(reloaded.promptTasks.last.prompt, '请提取表格');

    await reloaded.restoreDefaultPromptTasks();
    expect(reloaded.promptTasks.map((task) => task.id), ['translate', 'ocr', 'solve']);
    expect(reloaded.promptTasks.first.name, '翻译');

    final restored = SettingsStore();
    await restored.load();
    expect(restored.promptTasks.first.name, '翻译');
  });

  test('keeps an intentionally empty prompt task list', () async {
    SharedPreferences.setMockInitialValues({SettingsStore.promptTasksKey: '[]'});
    final store = SettingsStore();
    await store.load();
    expect(store.promptTasks, isEmpty);
  });

  test('drops the retired manual-input custom task on load', () async {
    SharedPreferences.setMockInitialValues({
      SettingsStore.promptTasksKey: jsonEncode([
        {'id': 'ocr', 'name': '识别文字', 'description': '', 'prompt': '提取文字', 'iconKey': 'text_fields'},
        {
          'id': 'custom',
          'name': '自定义',
          'description': '自己写提示词',
          'prompt': '',
          'iconKey': 'edit',
          'manualInput': true,
        },
      ]),
    });
    final store = SettingsStore();
    await store.load();
    expect(store.promptTasks.map((task) => task.id), ['ocr']);
  });

  test('upgrades the legacy default solve prompt', () async {
    SharedPreferences.setMockInitialValues({
      SettingsStore.promptTasksKey: jsonEncode([
        {
          'id': 'solve',
          'name': '解读题目',
          'description': '给出答案和关键步骤',
          'prompt': kLegacySolvePrompt,
          'iconKey': 'lightbulb',
        },
      ]),
    });
    final store = SettingsStore();
    await store.load();
    expect(store.promptTasks.single.prompt, kSolvePrompt);
    expect(store.promptTasks.single.name, '解答题目');
  });

  test('upgrades legacy translate and ocr prompts', () async {
    SharedPreferences.setMockInitialValues({
      SettingsStore.promptTasksKey: jsonEncode([
        {
          'id': 'translate',
          'name': '翻译',
          'description': '',
          'prompt': kLegacyTranslatePrompt,
          'iconKey': 'translate',
        },
        {
          'id': 'ocr',
          'name': '识别文字',
          'description': '',
          'prompt': kLegacyOcrPrompt,
          'iconKey': 'text_fields',
        },
      ]),
    });
    final store = SettingsStore();
    await store.load();
    expect(store.promptTasks[0].prompt, kTranslatePrompt);
    expect(store.promptTasks[1].prompt, kOcrPrompt);
  });

  test('upgrades previous-style translate and ocr prompts', () async {
    SharedPreferences.setMockInitialValues({
      SettingsStore.promptTasksKey: jsonEncode([
        {
          'id': 'translate',
          'name': '翻译',
          'description': '',
          'prompt': kLegacyTranslatePromptV2,
          'iconKey': 'translate',
        },
        {
          'id': 'ocr',
          'name': '识别文字',
          'description': '',
          'prompt': kLegacyOcrPromptV2,
          'iconKey': 'text_fields',
        },
      ]),
    });
    final store = SettingsStore();
    await store.load();
    expect(store.promptTasks[0].prompt, kTranslatePrompt);
    expect(store.promptTasks[1].prompt, kOcrPrompt);
  });

  test('upgrades markdown-era prompts to include markdown output rules', () {
    final translate = upgradeLegacyPromptTask(const PromptTask(
      id: 'translate',
      name: '翻译',
      description: '',
      prompt: kLegacyTranslatePromptV3,
      iconKey: 'translate',
    ));
    final ocr = upgradeLegacyPromptTask(const PromptTask(
      id: 'ocr',
      name: '识别文字',
      description: '',
      prompt: kLegacyOcrPromptV3,
      iconKey: 'text_fields',
    ));
    expect(translate.prompt, kTranslatePrompt);
    expect(ocr.prompt, kOcrPrompt);
    expect(translate.prompt, contains('```语言'));
    expect(ocr.prompt, contains(r'$...$'));
  });
}
