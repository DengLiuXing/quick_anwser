import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'api_log.dart';
import 'channels.dart';
import 'models.dart';
import 'pages/home_page.dart';
import 'session_store.dart';
import 'settings.dart';
import 'theme.dart';
import 'vision_api.dart';
import 'vision_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  final store = SessionStore();
  await store.init();
  final channels = ChannelStore();
  await channels.ensureLoaded();
  final settings = SettingsStore();
  await settings.load();
  final apiLog = ApiLogStore();
  final vision = VisionService(
    store: store,
    channels: channels,
    api: OpenAiVisionClient(log: apiLog),
  );
  runApp(QuickAnswerApp(
    store: store,
    channels: channels,
    vision: vision,
    apiLog: apiLog,
    settings: settings,
  ));
}

class QuickAnswerApp extends StatelessWidget {
  const QuickAnswerApp({
    super.key,
    required this.store,
    required this.channels,
    required this.vision,
    this.apiLog,
    this.settings,
  });

  final SessionStore store;
  final ChannelStore channels;
  final VisionService vision;
  final ApiLogStore? apiLog;
  final SettingsStore? settings;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: HomePage(
        store: store,
        channels: channels,
        vision: vision,
        apiLog: apiLog,
        settings: settings,
      ),
    );
  }
}
