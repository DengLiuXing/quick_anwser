# 拍立答（InstaAnswer）

即拍即答的多模态识图应用。选好任务提示词后连续拍照，每张照片独立调用 OpenAI 兼容的 `/chat/completions`，答案异步返回、不阻塞下一次拍摄。

- 当前交付平台：Android
- Flutter 3.50.1 / Dart 3.14.0
- 第一阶段 MVP 已完成，处于内部测试阶段

> 本轮只改展示名。内部标识仍为 `quick_answer` / `com.quickanswer.quick_answer`，未改 applicationId。

## 快速开始

```powershell
cd C:\Users\Acer\daily\coding\andorid\quick-anwser
flutter pub get
flutter analyze
flutter test
flutter run
```

## 构建 APK

```powershell
flutter build apk --debug
flutter build apk --release
```

产物位于 `build\app\outputs\flutter-apk\`。

## 签名约定

仓库内 `android/app/debug.keystore` 是团队共享调试签名，debug 与 release 构建都复用它，保证不同开发者的 APK 可以相互覆盖安装。不要改用本机默认签名，也不要提交生产 keystore。详见 [HANDOFF.md](HANDOFF.md) 第 4.4 节。

## 文档

- [HANDOFF.md](HANDOFF.md)：交接文档、环境配置、验收清单
- [PLAN.md](PLAN.md)：第一阶段实施计划与设计记录

## 数据与安全

API Key 保存在系统安全存储；照片压缩后直接发送到用户配置的模型服务，本机仅保存缩略图与答案，不保存原图。
