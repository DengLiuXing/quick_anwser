import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:quick_answer/channels.dart';
import 'package:quick_answer/main.dart';
import 'package:quick_answer/models.dart';
import 'package:quick_answer/session_store.dart';
import 'package:quick_answer/settings.dart';
import 'package:quick_answer/vision_service.dart';
import 'package:quick_answer/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory temp;
  late SessionStore store;
  late ChannelStore channels;
  late VisionService vision;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    temp = await Directory.systemTemp.createTemp('quick_answer_widget_');
    store = SessionStore(directoryProvider: () async => temp);
    await store.init();
    channels = ChannelStore();
    await channels.ensureLoaded();
    vision = VisionService(store: store, channels: channels);
  });

  tearDown(() async {
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  Future<void> pumpApp(WidgetTester tester, {SettingsStore? settings}) async {
    await tester.pumpWidget(
      QuickAnswerApp(store: store, channels: channels, vision: vision, settings: settings),
    );
    await tester.pumpAndSettle();
  }

  test('builds a markdown style sheet without assertion', () {
    final theme = ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF007AFF));
    final sheet = buildMarkdownStyleSheet(theme);
    expect(sheet.p?.fontSize, isNotNull);
    expect(sheet.code?.fontFamily, 'monospace');
  });

  testWidgets('home shows the empty state and the new task sheet offers the preset prompt modes', (tester) async {
    await pumpApp(tester);
    expect(find.text('拍立答'), findsOneWidget);
    expect(find.text('还没有任务'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '新建任务'));
    await tester.pumpAndSettle();
    expect(find.text('开始拍摄'), findsOneWidget);
    expect(find.text('识别文字'), findsOneWidget);
    expect(find.text('翻译'), findsNothing);
    expect(find.text('解答题目'), findsNothing);
    expect(find.text('自定义'), findsNothing);

    await tester.ensureVisible(find.text('识别文字'));
    await tester.tap(find.text('识别文字'));
    await tester.pumpAndSettle();
    expect(find.byType(RadioListTile<String>), findsNWidgets(3));
    expect(find.text('翻译'), findsOneWidget);
    expect(find.text('识别文字'), findsNWidgets(2));
    expect(find.text('解答题目'), findsOneWidget);

    await tester.ensureVisible(find.text('解答题目'));
    await tester.tap(find.text('解答题目'));
    await tester.pumpAndSettle();
    expect(find.byType(RadioListTile<String>), findsNothing);
    expect(find.text('翻译'), findsNothing);
    expect(find.text('识别文字'), findsNothing);
    expect(find.text('解答题目'), findsOneWidget);
    final start = find.widgetWithText(FilledButton, '开始拍摄');
    await tester.ensureVisible(start);
    expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
  });

  testWidgets('new task sheet inherits task prompts managed in settings', (tester) async {
    final settings = SettingsStore();
    await settings.load();
    await settings.upsertPromptTask(const PromptTask(
      id: 'table',
      name: '表格提取',
      description: '提取为 Markdown 表格',
      prompt: '请把图片中的表格提取为 Markdown 表格。',
      iconKey: 'summarize',
    ));
    await settings.deletePromptTask('solve');

    await pumpApp(tester, settings: settings);
    await tester.tap(find.widgetWithText(FilledButton, '新建任务'));
    await tester.pumpAndSettle();

    expect(find.text('识别文字'), findsOneWidget);
    await tester.tap(find.text('识别文字'));
    await tester.pumpAndSettle();
    expect(find.text('表格提取'), findsOneWidget);
    expect(find.text('解答题目'), findsNothing);

    await tester.ensureVisible(find.text('表格提取'));
    await tester.tap(find.text('表格提取'));
    await tester.pumpAndSettle();
    expect(find.text('翻译'), findsNothing);
    expect(find.text('表格提取'), findsOneWidget);
    expect(find.text('请把图片中的表格提取为 Markdown 表格。'), findsOneWidget);
  });

  testWidgets('home lists history and opens the session review', (tester) async {
    await tester.runAsync(() async {
      final session = store.beginSession(PromptChoice.solve);
      final bytes = img.encodeJpg(img.Image(width: 8, height: 8));
      final shot = await store.addShot(session, thumbnail: Uint8List.fromList(bytes));
      await store.completeShot(session, shot, '答案 42');
    });

    await pumpApp(tester);
    expect(find.text('历史任务'), findsOneWidget);
    expect(find.text('解答题目任务'), findsOneWidget);
    expect(find.text('1 张 · 1 已答'), findsOneWidget);

    await tester.tap(find.text('解答题目任务'));
    await tester.pumpAndSettle();
    expect(find.text('任务回顾'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('答案 42'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('答案 42'), findsOneWidget);
  });
}
