import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:quick_answer/channels.dart';
import 'package:quick_answer/main.dart';
import 'package:quick_answer/models.dart';
import 'package:quick_answer/session_store.dart';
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

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(QuickAnswerApp(store: store, channels: channels, vision: vision));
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
    expect(find.text('翻译'), findsOneWidget);
    expect(find.text('识别文字'), findsOneWidget);
    expect(find.text('解读题目'), findsOneWidget);
    expect(find.text('自定义'), findsOneWidget);

    await tester.tap(find.text('自定义'));
    await tester.pumpAndSettle();
    final start = find.widgetWithText(FilledButton, '开始拍摄');
    await tester.ensureVisible(start);
    expect(tester.widget<FilledButton>(start).onPressed, isNull);

    await tester.enterText(find.byType(TextField), '只写答案');
    await tester.pump();
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '开始拍摄')).onPressed, isNotNull);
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
    expect(find.text('解读题目任务'), findsOneWidget);
    expect(find.text('1 张 · 1 已答'), findsOneWidget);

    await tester.tap(find.text('解读题目任务'));
    await tester.pumpAndSettle();
    expect(find.text('任务回顾'), findsOneWidget);
    expect(find.text('答案 42'), findsOneWidget);
  });
}
