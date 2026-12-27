# 拍立答（InstaAnswer）交接文档

- 文档日期：2026-12-27
- 项目位置：`C:\Users\Acer\daily\coding\andorid\quick-anwser`
- 当前阶段：第一阶段 MVP 完成，当前版本 1.4.0，可用于内部测试；已在真机安装并验收 UI，真机相机实测和真实 API Key 联调仍未完成
- 相关文档：[PLAN.md](PLAN.md)（第一阶段实施计划与设计记录）

## 1. 项目是什么

“拍立答”（InstaAnswer）是一个 Flutter 手机应用，核心体验是：

> 先选好任务提示词，然后连续拍照；每张照片独立发给多模态大模型，答案异步返回，不阻塞下一次拍摄。

主要特点：

- OpenAI 兼容的 `/chat/completions` 接口，图片以 Base64 Data URL 随消息发送。
- 全新安装不预置模型渠道，渠道列表为空；需自行添加 OpenAI 兼容渠道（已有安装保留原渠道配置）。
- 支持多渠道配置、自定义 Base URL/模型、当前渠道切换、可选 reasoning effort；每个渠道保存一份 API Key。
- 一次任务内提示词固定；从「设置 → 任务提示词」管理的任务列表中横向卡片选择（默认预置 翻译 / 识别文字 / 解答题目，新建任务默认预选「识别文字」）。
- 照片按张独立请求，全局最多 4 个并发；后拍的答案可以先返回。
- 请求走 SSE 流式返回，答案增量显示。
- 每张照片统一保存一份最长边 1280 px 的 JPEG（与发给模型的图片相同），本地历史只保留这份图片和答案/错误信息，不再单独生成缩略图或维护原图保留阈值。

当前交付平台为 Android。

## 2. 当前状态

| 项目 | 状态 | 说明 |
| --- | --- | --- |
| 第一阶段功能代码 | 已完成 | 首页、新建任务、相机、拍摄记录抽屉、历史回顾、模型配置、任务提示词、设置、请求日志、关于页 |
| `flutter analyze` | 通过 | 无 analyzer 问题 |
| `flutter test` | 通过 | 49 个测试全部通过 |
| Debug APK 构建 | 通过 | 产物见下方 |
| 真机安装与 UI 验收 | 已进行 | 1.3.0 真机安装成功，首页/新建任务/设置/模型配置页面截图验收通过 |
| 真机相机实测 | 未进行 | 相机权限、预览旋转、连续拍摄性能仍需真机走验收清单 |
| 真实 API Key 联调 | 未进行 | 需要至少一个可用的多模态模型 Key |
| Release 签名与 Release 包 | 已构建（共享调试签名） | release 复用仓库内 `android/app/debug.keystore`，仅用于内部/测试分发；正式上架仍需生产签名 |
| iOS/其他平台 | 未适配/未验证 | 仅按 Android 交付 |

当前 Debug APK（debug 包体积大主要是 Dart 内核文件 `kernel_blob.bin` 等调试产物，不代表发布包大小）：

- 路径：`C:\Users\Acer\daily\coding\andorid\quick-anwser\build\app\outputs\flutter-apk\app-debug.apk`
- 大小：229,426,900 字节，约 229 MB（十进制）
- 生成时间：2026-12-15 23:42
- 该包仅供内部测试，不应作为正式发布包对外下发

当前 Release APK（fat APK，含 arm64-v8a / armeabi-v7a / x86_64 三套 ABI）：

- 路径：`C:\Users\Acer\daily\coding\andorid\quick-anwser\build\app\outputs\flutter-apk\app-release.apk`
- 大小：77,779,683 字节，约 74.2 MiB / 77.8 MB（十进制）
- 生成时间：2026-12-16 19:13
- 体积构成：约 72 MB（95%）是 `lib/` 下三套 ABI 的 `libapp.so`（Dart AOT 代码，13–15 MB/ABI）和 `libflutter.so`（8–12 MB/ABI）；`classes.dex` 约 0.95 MB，资源与字体约 0.8 MB。业务代码和依赖包占比极小。
- 目前保持三 ABI 合一的 fat APK 发布；安装到手机后系统只解压单个 ABI 的原生库，实际占用约 25–28 MB，无需拆分 ABI。

## 3. 已实现功能

### 3.1 首页

- 应用名“拍立答”，顶部为标题和当前渠道胶囊。
- 右上角菜单：请求日志、设置、应用关于。
- 历史任务列表卡片：时间、任务提示词名称、提示词摘要、最多 3 张缩略图、张数和状态；支持多选批量删除。
- 底部主按钮“新建任务”。
- 无历史记录时展示引导空状态。

### 3.2 新建任务

- 底部弹层以横向卡片选择任务提示词（默认预置 翻译 / 识别文字 / 解答题目，新建任务默认预选“识别文字”）；卡片下方为可滚动的提示词全文预览，提示词为空的任务不能开始。
- 任务提示词在「设置 → 任务提示词」中管理，支持新增、编辑、删除与恢复默认。
- 开始拍摄后进入相机；该任务内提示词固定，相机页不能修改。
- 未拍任何照片就返回首页，不会留下空任务。

### 3.3 相机与拍摄

- 全屏相机预览，默认后置摄像头；启动失败/权限被拒有错误提示和重试。
- 大快门按钮可连续拍摄。
- 快门只在系统拍照和读取临时文件期间短暂加锁，不等待压缩、上传或模型回答，因此可以连续拍。
- 照片处理链按拍摄顺序压缩入队；模型请求相互独立，可以乱序返回。
- 临时原图文件在读取后即删除。
- 顶部显示任务类型和“提示词已锁定”提示。

### 3.4 拍摄记录抽屉

- 从屏幕顶部拉下，整屏高度覆盖在相机预览和快门之上；抽屉展开时底部有“继续拍照”按钮，点击收起回到取景。
- 内容为横向 PageView，顺序为**从左到右由旧到新**（对应时间顺序）。包含：
  - 缩略展示的 1280 图片（点击可全屏查看、双指缩放）、拍摄时间、状态胶囊；
  - 识别中：加载动画和等待文案；
  - 已完成：可选中答案、复制按钮；
  - 失败：错误信息和失败状态。
- 抽屉展开时底部提供“继续拍照”按钮，点击收起抽屉回到取景。
- 抽屉收起期间，新照片的答案/失败到达时，会自动展开并定位到对应卡片。
- 抽屉已经展开时，答案更新只更新对应卡片，不强制切换用户正在看的页。
- 手动上滑/点收起可关闭抽屉。
- 收起后底部保留“拍摄记录”栏和 `已答/总数` 进度胶囊，可点击重新打开记录。

### 3.5 历史任务回顾

- 首页点击历史卡片进入“任务回顾”：提示词全文、任务时间、每张照片的图片、状态和答案预览。
- 拍摄记录列表的简短预览以紧凑 Markdown 渲染并做高度渐隐截断，同时省略答案开头约定输出的 `>已跳过：...` 说明（仅列表预览省略，详情与复制保留完整原文）。
- 点击单张进入详情：图片（点击可全屏查看、双指缩放）、时间、状态、完整答案、复制按钮。
- 识别中的卡片会随结果到达实时更新（首页和详情页监听同一个 `SessionStore`）。

### 3.6 模型配置

- 渠道列表显示当前使用渠道、名称、模型和 Base URL。
- 支持新增自定义渠道、编辑已有渠道、切换当前渠道、删除渠道（至少保留一个）。
- 编辑页字段：名称、Base URL、模型、API Key、推理强度（reasoning effort，可选）。
- 已有渠道编辑时 API Key 留空表示保持原 Key；也可勾选清除已保存 Key。
- 支持无 API Key 的本地 OpenAI 兼容端点。
- 全新安装时渠道列表为空，首页渠道胶囊和设置页均显示“未配置渠道”提示；添加第一个渠道后自动设为当前渠道。

### 3.7 任务提示词与设置

- 「设置 → 任务提示词」：列出任务提示词，支持新增、编辑、删除，恢复默认会覆盖当前配置为 翻译 / 识别文字 / 解答题目。
- 设置页有“拍照后自动展开结果抽屉”开关（默认开启）。
- 首页菜单“请求日志”可查看近期 API 请求记录（耗时、推理字符数等）。

### 3.8 关于页

- 应用介绍、模型/数据说明、隐私相关说明。
- 可打开 Flutter 许可证页面。
- 当前版本默认显示 `1.4.0`。

## 4. 环境要求与运行

### 4.1 已验证的开发环境

- Flutter 3.50.1 / Dart 3.14.0
- Android SDK 37.0.0
- Android Gradle Plugin 9.3.1
- Kotlin 2.4.20
- Gradle 9.5.0
- Java 源码/字节码目标：17
- JDK 21 足够构建和运行：`C:\Users\Acer\.jdks\jdk-21`（Microsoft OpenJDK 21.0.13.1 LTS）
- 构建机是 Windows，下文命令以 PowerShell 为例。

说明：当前 Debug / Release APK 均已用 JDK 21（上方 `JAVA_HOME`）构建；Android Studio 自带 JBR 是 JDK 25，不需要使用。

### 4.2 JAVA_HOME 注意事项

本机用户级 `JAVA_HOME` 已指向 `C:\Users\Acer\.jdks\jdk-21`，但 DSH 等已经启动的进程可能没有继承新的用户环境变量，表现为当前终端里 `JAVA_HOME` 为空、Flutter/Gradle 报找不到 Java。

在当前 PowerShell 会话临时设置即可：

```powershell
$env:JAVA_HOME = "C:\Users\Acer\.jdks\jdk-21"
```

也可以在新终端或重启 DSH 后让其自动继承。必要时可执行：

```powershell
flutter config --jdk-dir="C:\Users\Acer\.jdks\jdk-21"
```

### 4.3 常用命令

```powershell
cd C:\Users\Acer\daily\coding\andorid\quick-anwser
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --debug
```

构建 Release 包（当前复用仓库内共享调试签名，仅用于内部/测试分发，不是正式上架签名）：

```powershell
flutter build apk --release
```

安装 Debug APK 到已连接的 Android 设备：

```powershell
adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

首次 Gradle 构建在这台机器上耗时约 285 秒，并自动安装了 CMake 3.22.1；后续构建会更快。

### 4.4 共享调试签名（必读）

仓库内 `android/app/debug.keystore` 是团队共享的调试签名，已被 `android/app/build.gradle.kts` 的 `signingConfigs.debug` 引用；`release` 构建也复用该配置。**所有开发者必须使用这份签名，不要改用自己的 `~/.android/debug.keystore`。**

- 签名信息：PKCS12，别名 `androiddebugkey`，store/key 密码均为 `android`，DN 为 `CN=Android Debug, O=Android, C=US`。
- 证书 SHA-256：`1B:D1:B5:66:97:90:C6:04:B2:52:E5:C2:BD:87:30:4E:46:5E:DF:6F:81:69:33:97:83:6B:5B:18:26:91:C6:B6`。
- `android/.gitignore` 只对 `app/debug.keystore` 放行；其他 `*.keystore`、`*.jks` 仍被忽略，生产 keystore 不要提交。
- 不要删除/替换该文件，也不要在 `build.gradle.kts` 中修改 `storeFile`、`keyAlias` 或密码。否则同一台设备安装不同开发者的包时会报签名冲突（“应用未安装”）。
- 校验构建产物签名是否与仓库 keystore 一致：

```powershell
keytool -list -v -keystore android\app\debug.keystore -storepass android
& "$env:ANDROID_HOME\build-tools\36.0.0\apksigner.bat" verify --print-certs build\app\outputs\flutter-apk\app-release.apk
```

`apksigner` 输出的 `Signer #1 certificate SHA-256 digest` 应为 `1bd1b5669790c604b252e5c2bd87304e465edf6f81693397836b5b182691c6b6`（不带冒号的小写形式）。若指纹不一致，先用 `git status` / `git diff` 检查 `android/app/build.gradle.kts` 和 keystore 是否被本地改动。

## 5. 模型接入与接口约定

### 5.1 接口形态

- 请求：`POST {baseUrl}/chat/completions`
- Base URL 会先去掉末尾的 `/`；如果已经以 `/chat/completions` 结尾则直接使用，不重复拼接。
- 兼容的请求结构：

```json
{
  "model": "deepseek-flash",
  "stream": true,
  "reasoning_effort": "high",
  "messages": [
    {
      "role": "user",
      "content": [
        { "type": "text", "text": "提示词" },
        {
          "type": "image_url",
          "image_url": {
            "url": "data:image/jpeg;base64,<压缩后的 JPEG>",
            "detail": "high"
          }
        }
      ]
    }
  ]
}
```

- 只有当渠道配置了非空 API Key 时才发送 `Authorization: Bearer <key>`。
- 响应为 SSE 流式，逐步解析 `choices[0].delta.content` 增量拼接；同时兼容非流式响应 `choices[0].message.content` 及 content 为字符串或分段数组两种形态。
- 请求超时 120 秒。
- 当前接口只覆盖 OpenAI 兼容的 `/chat/completions` 文本+图片消息，不含函数调用或其他专有端点。

### 5.2 错误处理

- HTTP 401、402/403、404、413、429、5xx 会转换为中文错误提示。
- 网络超时、Socket/TLS 异常、非 JSON 响应、空答案等情况也会显示为单张照片的失败状态。
- 一张照片失败不会阻塞其他照片，也不会阻断后续拍摄。

### 5.3 图片处理参数

- 统一图片：裁剪并摆正后缩放为最长边 1280 px，JPEG 质量 85；同一份数据用于上传模型和本地历史保存。
- 解码后先按 EXIF 方向摆正，再裁剪/缩放。
- 图片使用 `image` 包处理，并放到 `compute` isolate 中执行。
- 不再生成 320 px 缩略图，也不再保留原始相机文件；列表缩略展示直接用 1280 图按显示尺寸解码缓存。
- DeepSeek 官方视觉文档（本次开发时查阅）说明：`deepseek-flash` 支持图片输入，旧视觉实验模型已弃用；JPEG/PNG/GIF/WebP 可接受，请求体上限 48 MiB，单张内联图上限 32 MiB，最长边 8192 px。本 App 的 1280 px JPEG 明显低于这些限制。

### 5.4 API Key 安全

- API Key 存在 `flutter_secure_storage`，键为 `quick_answer.apikey.<渠道 id>`。
- 渠道元数据存在 `shared_preferences`，键 `quick_answer.channels.v1`，不包含 API Key。
- 当前使用的渠道 id 存在 `quick_answer.active_channel`。
- Profile/调试时不要导出带真实 Key 的手机数据或日志。
- 应用没有内置任何厂商 Key。

### 5.5 网络传输注意

AndroidManifest 打开了 `usesCleartextTraffic="true"`，用于支持用户配置局域网 HTTP 端点。正式对外发布前应权衡：如果只允许 HTTPS，可收紧明文流量配置；否则要明确告知用户，其自定义端点可能是明文 HTTP。

## 6. 数据存储

应用文档目录下：

```text
sessions/
  <sessionId>/
    session.json
    <shotId>.jpg
```

`session.json` 结构：

```json
{
  "id": "1734180000000000-0",
  "createdAt": "2026-12-14T21:50:00.000",
  "promptName": "解答题目",
  "prompt": "……提示词全文……",
  "shots": [
    {
      "id": "1734180001000000-0",
      "createdAt": "2026-12-14T21:50:01.000",
      "imageFile": "1734180001000000-0.jpg",
      "status": "done",
      "answer": "……答案……",
      "error": null
    }
  ]
}
```

- `status`：`pending`、`done`、`error`。
- 每张照片只保存一份 1280 px 图片、答案/错误文本和元数据，没有单独缩略图或相机原始文件。
- 兼容旧数据：旧 `session.json` 中的 `thumbFile` 按主图读取；如果旧记录还带有 `originalFile` 且文件存在，加载时会提升为唯一主图并清理旧缩略图。
- 任务启动时如果发现有 `pending` 照片，会转为 `error`，错误文案为“应用已关闭，识别中断”。
- 空任务目录会被清理；任务列表按 `createdAt` 倒序加载。
- 保存采用“写临时文件→删除旧文件→改名”的方式，并按任务串行写入。
- 会话 JSON 目前没有 schema version 字段，后续若改结构需要自行兼容旧数据或增加迁移；旧版本 `promptKind` 字段在读取时会兼容映射为 `promptName`。

## 7. 源码地图

```text
lib/
  main.dart                 应用初始化、竖屏锁定、主题、MaterialApp
  models.dart               数据模型、渠道/会话/照片 JSON、URL 拼接
  prompt_tasks.dart         任务提示词（内置默认、增删改、JSON 存取）
  settings.dart             设置项存储（自动展开抽屉、任务提示词）
  api_log.dart              API 请求日志
  format.dart               时间格式化
  channels.dart             渠道持久化、默认渠道、当前渠道、API Key 读写
  vision_api.dart           OpenAI 兼容请求构建、HTTP 调用、响应解析、错误转换
  vision_service.dart       全局请求队列（最多 4 并发）、调用 API、回写结果
  session_store.dart        本地历史、缩略图、JSON 存取、中断恢复
  image_processor.dart      解码、摆正、缩放、JPEG 压缩、缩略图生成
  theme.dart                固定种子色主题、圆角等设计 token
  widgets.dart              通用卡片、缩略图、状态胶囊、提示词类型胶囊
  pages/
    home_page.dart          首页
    new_session_sheet.dart  新建任务底部弹层
    camera_page.dart        相机、快门、拍摄记录抽屉
    session_detail_page.dart 任务回顾和单张答案详情
    models_page.dart        模型渠道列表
    channel_edit_page.dart  渠道编辑/删除
    settings_page.dart      设置
    prompt_tasks_page.dart  任务提示词管理
    prompt_task_edit_page.dart 任务提示词编辑
    log_page.dart           请求日志
    about_page.dart         关于和许可证

test/
  models_test.dart
  image_processor_test.dart
  session_store_test.dart
  settings_test.dart
  vision_api_test.dart
  vision_service_test.dart
  widget_test.dart

android/
  app/src/main/AndroidManifest.xml  相机/网络权限、应用名、明文流量
  app/build.gradle.kts              namespace、签名配置
  settings.gradle.kts               AGP/Kotlin 版本
```

### 主要调用链

1. 首页“新建任务” → `showNewSessionSheet` 返回 `PromptChoice` → `SessionStore.beginSession` → 打开 `CameraPage`。
2. 快门 → `takePicture` → 读取临时文件并删除 → 按拍摄顺序 `compute(processCaptureTask, ...)` → `SessionStore.addShot` 保存缩略图，状态 `pending` → `VisionService.enqueue`。
3. `VisionService` 解析当前渠道快照，进入全局队列（最多 4 个并发）→ 调用 `VisionApi.ask` → 成功走 `SessionStore.completeShot`，失败走 `SessionStore.failShot`。
4. `SessionStore` 是 `ChangeNotifier`；首页、相机记录抽屉、历史详情页据此实时刷新。
5. 相机页返回首页时，如果该任务还为空白会被清理；尚未完成的网络请求不会取消，继续写入历史和通知界面。

### 关键设计决定

- 没有引入 Riverpod/Bloc 等状态管理库，直接使用 `ChangeNotifier` 和 `ListenableBuilder`，保持依赖最少。
- UI 使用 `package:material_ui/material_ui.dart`（Material 3 Expressive 风格的官方 Material UI 库），不使用旧的 `package:flutter/material.dart`。
- 主题固定使用种子色 `#007AFF`，不启用动态取色；亮色/暗色分别构建，卡片默认不使用阴影。
- 每个渠道只配置一个多模态模型，不拆分视觉/语言模型；这是有意保持第一阶段简单，未来有需要再增加两阶段配置。
- 每张照片入队时取当时当前渠道的快照，之后切换渠道不影响已经入队的请求。
- 请求使用 SSE 流式返回，`VisionService` 通过 `onDelta` 将增量答案写回对应照片。

## 8. 验证记录

已在项目中执行并通过：

- `flutter analyze`：无问题。
- `flutter test`：49 个用例全部通过，覆盖：
  - 渠道 URL 拼接、数据模型；
  - 图片压缩/1280 尺寸与解码失败；
  - 会话创建、保存、重载、pending 转中断错误、空任务清理、排序竞态、旧原图迁移；
  - OpenAI 兼容请求构造与响应/错误解析；
  - 队列并发上限与乱序完成回写；
  - 设置项与任务提示词存取；
  - 预览前缀省略、首页空状态/新建任务弹层/历史展示/全屏查看/列表 Markdown 预览等 Widget 测试。
- `flutter build apk --debug`：成功，生成上述 Debug APK。
- `flutter build apk --release`：成功，生成上述 Release APK（共享调试签名）。
- `flutter doctor -v`（手动设置 `JAVA_HOME` 为 JDK 21 后）：Android toolchain 通过，识别到 Android SDK 37.0.0 和 JDK 21。
- 真机 UI 验收：1.3.0 已安装到真机，首页、新建任务弹层横向卡片与提示词预览滚动、设置、模型配置页面验收通过。

未进行的验证：

- 未验证真机相机权限、预览旋转、前后台切换、连续拍摄性能。
- 未使用真实 API Key 调用 DeepSeek 或其他模型，也没有验证真实图片识别的准确性和耗时。
- 未使用生产签名构建 Release APK；当前 Release 仅使用共享调试签名。

## 9. 真机验收清单

下发或联调前建议逐项确认：

- [ ] 安装 Debug/候选 APK，首次启动不崩溃。
- [ ] 全新安装进入“模型配置”，确认渠道列表为空、首页与设置显示未配置；添加自定义渠道并填写 Key，确认成为当前渠道。
- [ ] 用错误 Key 拍一张，确认显示单张失败且不影响继续拍摄；改回正确 Key 后恢复成功。
- [ ] 新增一个自定义渠道，验证 URL 末尾斜杠/完整 `/chat/completions` 两种情况拼接正确；切换当前渠道后拍摄使用新渠道。
- [ ] 删除渠道至少保留一个；编辑已有渠道不填 Key 时原 Key 仍可用。
- [ ] 新建任务（选任一任务提示词），连续拍 3 张以上：快门不阻塞，卡片分别进入识别中，答案可乱序返回。
- [ ] 快门按下时抽屉收起；新结果到达时抽屉自动展开到该卡片；抽屉已打开时不被强制切页。
- [ ] 左右滑动记录卡片，页码指示正确；上滑/拖动可收起抽屉。
- [ ] 在“设置 → 任务提示词”新增/编辑一个任务提示词，确认新建任务列表同步出现；拍摄过程中提示词保持锁定。
- [ ] 拍摄后、答案未返回时返回首页：历史卡片仍在，稍后补齐答案；再进入任务详情可以看到。
- [ ] 识别中强制关闭 App：重新打开后该照片显示“应用已关闭，识别中断”，不显示一直转圈。
- [ ] 拒绝相机权限以及恢复权限后的错误提示/重试流程。
- [ ] 切到后台再回来，相机预览正常，不卡死。
- [ ] 历史详情页可查看完整答案并复制。
- [ ] 关于页可打开许可证页面。
- [ ] 使用无 Key 的本地/局域网 compatible 端点（如可用）确认可选。

## 10. 已知限制与风险

1. **真机/真实 Key 侧重未实测**：已完成真机安装与 UI 验收，但真实相机、连续拍摄及端到端模型效果还需验收。
2. **Release 仍使用共享调试签名**：`android/app/build.gradle.kts` 的 release 复用仓库内 `android/app/debug.keystore`，用于保证开发者之间 APK 可相互覆盖安装；正式上架前必须改为生产 keystore 并重新生成/验证 Release APK。
3. **默认应用图标仍是 Flutter 模板图标**：应用名已是“拍立答”，但 `android/app/src/main/res/mipmap-*` 还没有替换为正式图标。
4. **README 与 pubspec 描述已更新**：已从 Flutter 模板文案改为“拍立答 / InstaAnswer”项目说明；后续功能变化需同步维护。
5. **版本号有硬编码处**：`about_page.dart` 的默认版本是 `1.4.0`，不一定跟 `pubspec.yaml` 的版本自动同步；发版改版本号时要一起检查。
6. **功能边界**：暂不支持失败照片单独重试、编辑历史任务提示词、图库选图、镜头切换/闪光灯、Token 用量统计、费用控制。
7. **提示词固定**：这是当前产品规则，不是缺陷；如果后续业务希望调整，需要同时改相机页和新会话逻辑。
8. **只有单个多模态模型通道配置**：没有“识图模型+聊天模型”两阶段配置；某些模型如果只支持文本或对图片输入有特殊限制，需要用户自行选择支持视觉输入的模型。
9. **兼容性范围有限**：仅实现 OpenAI 风格 `/chat/completions` 的常见文本+图片消息结构和 SSE 流式协议，不保证各家兼容服务的扩展字段、特殊 content 格式都能工作。
10. **明文流量全局放开**：见 5.5；正式分发前按安全要求收紧。
11. **无数据 schema version**：后续修改 `session.json` 需要自行保证兼容。
12. **测试覆盖不均**：`camera_page.dart` 涉及相机插件与抽屉动画，目前没有自动化 Widget 测试覆盖，主要依赖真机手工验收。
13. **首次构建依赖下载**：Gradle/CMake/Android 组件第一次构建较慢，网络环境不稳时要预留时间。
14. **iOS 未适配**：未在 `Info.plist` 配置相机权限，也未验证 iOS 构建。

## 11. 下发前必须确认

- [ ] 按第 9 节在目标真机完成一轮验收，至少覆盖真实 Key、连续拍摄、乱序回答、中断恢复、权限拒绝。
- [ ] 内部测试统一使用仓库共享 `android/app/debug.keystore`（见 4.4）；正式上架前另外配置生产签名 keystore，执行 `flutter build apk --release` 并安装验证；不要把 Debug APK 当作正式包对外分发。
- [ ] 决定是否保留全局明文 HTTP；若面向公网用户，优先考虑只允许 HTTPS。
- [ ] 同步版本号（`pubspec.yaml` 与关于页默认版本）、替换应用图标、清理模板 README/pubspec 描述。
- [ ] 对外说明会向用户配置的模型服务发送照片和提示词，API Key 由用户自行提供并保存在设备安全存储中。
- [ ] 明确内部测试/正式发布的渠道，附上对应 APK 路径和本交接文档。

## 12. 后续建议（第二阶段候选）

1. 失败照片重试、单张重新请求、错误分类展示。
2. 请求耗时与 Token 用量展示、渠道“测试连接”按钮。
3. 渠道导入/导出、更多 OpenAI 兼容预设、代理/自定义鉴权头支持。
4. 如果单阶段回答质量不够，再增加“识图模型 → 语言模型”两阶段配置与路由。
5. 图库选图、镜头切换、闪光灯、图片裁剪等拍摄增强。
6. iOS 适配、Application ID/签名/正式图标、CI 构建与自动测试。
7. 为 `session.json` 增加 schema version 和迁移逻辑。

## 13. 交接清单

- 源码：`C:\Users\Acer\daily\coding\andorid\quick-anwser`
- 计划与设计记录：`C:\Users\Acer\daily\coding\andorid\quick-anwser\PLAN.md`
- 交接文档：`C:\Users\Acer\daily\coding\andorid\quick-anwser\HANDOFF.md`
- 共享调试签名：`C:\Users\Acer\daily\coding\andorid\quick-anwser\android\app\debug.keystore`（团队统一，勿替换）
- 当前内部测试包：`C:\Users\Acer\daily\coding\andorid\quick-anwser\build\app\outputs\flutter-apk\app-debug.apk`
- 当前 Release 测试包：`C:\Users\Acer\daily\coding\andorid\quick-anwser\build\app\outputs\flutter-apk\app-release.apk`
- 构建日志：`C:\Users\Acer\daily\coding\andorid\quick-anwser\build\build_apk.log`
- 接手后第一步：按第 4 节配置环境 → 阅读 4.4 并确认使用共享调试签名 → 运行 `flutter test` → 在真机安装并执行第 9 节验收 → 处理第 11 节的发布前事项
