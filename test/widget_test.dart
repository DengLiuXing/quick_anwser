import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:quick_answer/channels.dart';
import 'package:quick_answer/main.dart';
import 'package:quick_answer/models.dart';
import 'package:quick_answer/pages/models_page.dart';
import 'package:quick_answer/pages/session_detail_page.dart';
import 'package:quick_answer/pages/settings_page.dart';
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

  testWidgets('AnswerMarkdown renders inline LaTeX together with GFM tables', (tester) async {
    const data = r'''**1.** \(\operatorname{tr}(A)=2\)，\(\det(A)=0\)。  
关键步骤：\(A^2=A\) 说明 \(A\) 的特征值只能是 \(0\) 或 \(1\)，且可对角化；\(\operatorname{rank}(A)=2\) 故非零特征值个数为 \(2\)，因此迹为 \(2\)；又因 \(3\times3\) 矩阵秩为 \(2<3\)，故行列式为 \(0\)。

\[
\frac{a}{b}+\frac{1}{2}\begin{pmatrix}1&0\\0&1\end{pmatrix}
\]

| 列 | 值 |
| --- | --- |
| x | 1 |''';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AnswerMarkdown(data: data),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Parser Error'), findsNothing);
    expect(find.byType(Table), findsOneWidget);
  });

  testWidgets('code block hands horizontal swipe to parent PageView at edges', (tester) async {
    final controller = PageController();
    var page = 0;
    const line =
        'final value = computeSomething(1234567890, 9876543210); final value = computeSomething(1234567890, 9876543210);';
    Widget pageContent(int index) => SingleChildScrollView(
          child: AnswerMarkdown(
            data: '题目 $index\n\n```dart\n$line\n$line\n```',
            onSwipeLeft: index < 1
                ? () => controller.animateToPage(
                      index + 1,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                    )
                : null,
            onSwipeRight: index > 0
                ? () => controller.animateToPage(
                      index - 1,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                    )
                : null,
          ),
        );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PageView.builder(
            controller: controller,
            itemCount: 2,
            onPageChanged: (index) => page = index,
            itemBuilder: (context, index) => pageContent(index),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final horizontal = find.byWidgetPredicate(
      (widget) => widget is SingleChildScrollView && widget.scrollDirection == Axis.horizontal,
    );
    expect(horizontal, findsOneWidget);

    await tester.drag(horizontal, const Offset(-1400, 0));
    await tester.pumpAndSettle();
    expect(page, 1);

    await tester.drag(horizontal.first, const Offset(1000, 0));
    await tester.pumpAndSettle();
    expect(page, 0);
  });

  testWidgets('home shows the empty state and the new task sheet offers the preset prompt modes', (tester) async {
    await pumpApp(tester);
    expect(find.text('拍立答'), findsOneWidget);
    expect(find.text('还没有任务'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '新建任务'));
    await tester.pumpAndSettle();
    expect(find.text('开始拍摄'), findsOneWidget);
    expect(find.text('识别文字'), findsOneWidget);
    expect(find.text('翻译'), findsOneWidget);
    expect(find.text('解答题目'), findsOneWidget);
    expect(find.text('识别文字并翻译成中文'), findsOneWidget);
    expect(find.text('按原样提取图片中的文字'), findsNWidgets(2));
    expect(find.text('给出答案和关键步骤'), findsOneWidget);
    expect(find.text('自定义'), findsNothing);

    await tester.tap(find.text('解答题目'));
    await tester.pumpAndSettle();
    expect(find.text('翻译'), findsOneWidget);
    expect(find.text('识别文字'), findsOneWidget);
    expect(find.text('解答题目'), findsOneWidget);
    expect(find.text('给出答案和关键步骤'), findsNWidgets(2));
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
    expect(find.text('表格提取'), findsOneWidget);
    expect(find.text('解答题目'), findsNothing);

    await tester.ensureVisible(find.text('表格提取'));
    await tester.tap(find.text('表格提取'));
    await tester.pumpAndSettle();
    expect(find.text('翻译'), findsOneWidget);
    expect(find.text('表格提取'), findsOneWidget);
    expect(find.text('提取为 Markdown 表格'), findsNWidgets(2));
    expect(find.text('请把图片中的表格提取为 Markdown 表格。'), findsOneWidget);
  });

  testWidgets('home batch deletes selected history records', (tester) async {
    await tester.runAsync(() async {
      final bytes = img.encodeJpg(img.Image(width: 8, height: 8));
      final solve = store.beginSession(PromptChoice.solve);
      final solveShot = await store.addShot(solve, image: Uint8List.fromList(bytes));
      await store.completeShot(solve, solveShot, '答案 42');
      await Future<void>.delayed(const Duration(milliseconds: 2));
      final ocr = store.beginSession(PromptChoice.ocr);
      final ocrShot = await store.addShot(ocr, image: Uint8List.fromList(bytes));
      await store.completeShot(ocr, ocrShot, '文字');
    });

    await pumpApp(tester);
    expect(find.text('历史任务'), findsOneWidget);
    await tester.tap(find.text('管理'));
    await tester.pump();
    expect(find.text('已选 0 项'), findsOneWidget);
    expect(find.text('请选择要删除的记录'), findsOneWidget);

    await tester.tap(find.text('解答题目任务'));
    await tester.pump();
    expect(find.text('已选 1 项'), findsOneWidget);
    expect(find.text('删除所选（1）'), findsOneWidget);

    await tester.tap(find.text('全选'));
    await tester.pump();
    expect(find.text('已选 2 项'), findsOneWidget);
    expect(find.text('取消全选'), findsOneWidget);

    await tester.tap(find.text('删除所选（2）'));
    await tester.pumpAndSettle();
    expect(find.text('删除历史记录？'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '删除'));
    await tester.pumpAndSettle();

    expect(store.sessions, isEmpty);
    expect(find.text('还没有任务'), findsOneWidget);
  });

  testWidgets('home lists history and opens the session review', (tester) async {
    await tester.runAsync(() async {
      final session = store.beginSession(PromptChoice.solve);
      final bytes = img.encodeJpg(img.Image(width: 8, height: 8));
      final shot = await store.addShot(session, image: Uint8List.fromList(bytes));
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

  testWidgets('fresh install shows empty channel info', (tester) async {
    final settings = SettingsStore();
    await settings.load();
    await pumpApp(tester, settings: settings);
    expect(find.text('未配置渠道'), findsOneWidget);
    expect(find.textContaining('DeepSeek'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(settings: settings, channels: channels),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('尚未配置渠道，点击添加'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(home: ModelsPage(channels: channels)),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 个'), findsOneWidget);
    expect(find.text('还没有模型渠道，点击下方按钮添加 OpenAI 兼容渠道。'), findsOneWidget);
    expect(find.text('添加自定义渠道'), findsOneWidget);
  });

  testWidgets('shot detail opens the image full screen on tap', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late Session session;
    late Shot shot;
    await tester.runAsync(() async {
      final bytes = img.encodeJpg(img.Image(width: 8, height: 8));
      session = store.beginSession(PromptChoice.solve);
      shot = await store.addShot(session, image: Uint8List.fromList(bytes));
      await store.completeShot(session, shot, '答案 42');
    });
    await tester.pumpWidget(
      MaterialApp(
        home: ShotDetailPage(store: store, session: session, shot: shot),
      ),
    );
    await tester.pump();
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(find.byIcon(Icons.zoom_in_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.zoom_in_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('shot list preview renders markdown without the leading skip notice', (tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late Session session;
    await tester.runAsync(() async {
      final bytes = img.encodeJpg(img.Image(width: 8, height: 8));
      session = store.beginSession(PromptChoice.ocr);
      final shot = await store.addShot(session, image: Uint8List.fromList(bytes));
      await store.completeShot(
        session,
        shot,
        '>已跳过：顶部状态栏\n\n**加粗要点**\n\n- 第一项\n- 第二项',
      );
    });
    await tester.pumpWidget(
      MaterialApp(home: SessionDetailPage(store: store, session: session)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('**'), findsNothing);
    expect(find.textContaining('顶部状态栏'), findsNothing);
    expect(find.textContaining('加粗要点'), findsWidgets);

    await tester.tap(find.text('已完成'));
    await tester.pumpAndSettle();
    expect(find.text('拍摄详情'), findsOneWidget);
    expect(find.textContaining('顶部状态栏'), findsWidgets);
  });
}
