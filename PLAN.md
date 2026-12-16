# 拍立答（InstaAnswer） quick_answer · 第一阶段计划

## 产品目标

用 Flutter 做一个 Android 优先的“拍下即得答案”小工具：开始一个任务后连续拍摄题目/画面，每张照片独立异步地交给 OpenAI 兼容的多模态模型，答案直接出现在相机上方的可滑动抽屉里，不中断拍摄。

默认预置一个 DeepSeek 渠道方便测试：`https://api.deepseek.com`，模型 `deepseek-flash`。接口按 OpenAI 兼容的 `/chat/completions` 多模态消息格式实现，图片以内联 JPEG data URL 发送。

## 第一阶段范围（本阶段）

### 1. 首页
- 历史任务列表：时间、任务提示词名称/摘要、最近 3 张缩略图、张数与识别状态统计；支持多选批量删除。
- 当前模型胶囊，点击进入模型配置。
- 右上角菜单：请求日志、设置、应用关于。
- 底部“新建任务”按钮。

### 2. 新建任务
- 底部弹层以横向卡片选择任务提示词，可在「设置 → 任务提示词」管理，默认预置 翻译 / 识别文字 / 解答题目，新建任务默认预选「识别文字」；提示词全文在卡片下方可滚动预览。
- 一旦开始拍摄，本任务的提示词固定，不在相机会话中切换。
- 开始拍摄后进入全屏相机。

### 3. 相机与答案抽屉
- 全屏后置相机预览，圆形快门，支持连续拍摄。
- 拍照不等待答案：每张照片独立请求，最多 4 个请求并发；后拍的照片可以先出答案。
- 抽屉在相机上方整屏高度覆盖，上滑收起，下拉/点击展开；展开时底部有“继续拍照”按钮。
- 按拍照时间从旧到新排列答案卡片（旧的靠左、新的靠右），左右滑动切换，每张卡片独立显示“识别中 / 答案 / 识别失败”。
- 抽屉关闭时新答案到达是否自动展开由设置项“拍照后自动展开结果抽屉”决定（默认开启）；抽屉已展开时只更新对应卡片，不打断用户当前查看。
- 答案可复制；失败显示可读错误原因（如 Key 无效、余额不足、模型不存在、超时等）。
- 离开相机不取消已发出的请求；答案仍写入对应历史任务。

### 4. 图片与历史存储
- 拍摄原图只在内存/临时文件中处理，用完删除，不写入历史。
- 上传图：最长边压缩至 1280、JPEG 质量 85；缩略图：最长边 320、JPEG 质量 72。
- 每个任务保存：创建时间、提示词名称与内容、照片列表（缩略图文件、时间、状态、答案或错误）。
- 路径：应用文档目录下 `sessions/<sessionId>/session.json` 与 `<shotId>.jpg`。
- 应用被强制关闭时，仍处于“识别中”的记录在下次启动标记为失败（“应用已关闭，识别中断”）。

### 5. 模型配置
- 多渠道管理：预置 DeepSeek 渠道 + 自定义 OpenAI 兼容渠道（名称、Base URL、模型名、API Key）。
- 字段保存在 `shared_preferences`，API Key 单独保存在 `flutter_secure_storage`，不写入渠道 JSON。
- 允许不填 API Key（适配本地无鉴权端点）。
- 端点自动归一化：Base URL 末尾斜杠忽略；未以 `/chat/completions` 结尾时自动补全。
- 请求：`POST {endpoint}`，`Authorization: Bearer <key>`（仅在填写 Key 时），`messages` 含文本与 `image_url`（`data:image/jpeg;base64,...`，`detail: high`），`stream: true` 走 SSE 流式返回；渠道可选填 `reasoning_effort`。
- 支持新增、编辑、删除（至少保留一个渠道）、切换当前渠道。

### 6. 历史回顾
- 任务回顾页：任务信息、完整提示词、全部拍摄记录及状态/答案摘要。
- 单张详情页：缩略图、提示词名称、状态、完整答案与复制。

### 7. Android 配置
- 清单中加入 `INTERNET`、`CAMERA` 权限和相机特性声明。
- 应用名改为“拍立答”（英文名 InstaAnswer）；开启 `usesCleartextTraffic`，便于连接局域网 HTTP 自建端点。

### 8. 应用关于
- 应用信息、版本号、本地数据与隐私说明、开源许可页入口。

## 代码结构

```
lib/
  main.dart                 入口、依赖装配、主题
  models.dart               渠道/会话/拍摄记录模型与默认提示词
  prompt_tasks.dart         任务提示词（内置默认、增删改、JSON 存取）
  settings.dart             设置项存储（自动展开抽屉、任务提示词）
  api_log.dart              API 请求日志（耗时、推理字符数）
  channels.dart             渠道存储与当前渠道解析
  format.dart               时间与文本格式化
  image_processor.dart      上传图/缩略图压缩
  session_store.dart        会话历史持久化（串行写入、损坏数据容错）
  vision_api.dart           OpenAI 兼容多模态请求与错误映射
  vision_service.dart       全局 4 并发请求队列
  theme.dart                Material 3 主题与固定设计 token（种子色 #007AFF）
  widgets.dart              通用卡片、缩略图、状态徽标
  pages/
    home_page.dart          首页
    new_session_sheet.dart  新建任务弹层
    camera_page.dart        相机、答案抽屉
    models_page.dart        渠道列表
    channel_edit_page.dart  渠道编辑
    settings_page.dart      设置
    prompt_tasks_page.dart  任务提示词列表/恢复默认
    prompt_task_edit_page.dart 任务提示词编辑
    log_page.dart           请求日志
    session_detail_page.dart 任务回顾与拍摄详情
    about_page.dart         关于
test/
  models_test.dart
  image_processor_test.dart
  session_store_test.dart
  settings_test.dart
  vision_api_test.dart
  vision_service_test.dart
  widget_test.dart
```

## 关键设计约定

- 状态与依赖保持简单：`ChangeNotifier` + 构造函数注入，不引入额外状态管理框架。
- 视觉风格：Material 3 Expressive 方向，固定种子色 `#007AFF`，不启用动态取色；浅色背景与白色卡片分层；圆角 token 见 `theme.dart`（卡片 24、块 16、标签页 12、徽标 10、按钮 16）；卡片无阴影，靠表面色区分层级。
- 相机取景采用 `BoxFit.cover` 填满屏幕，抽屉滑动区域位于相机取景之上。
- 会话 `addShot` 按创建时间倒序插入，防止“离开相机后历史列表重新移除空会话”与“异步处理完成补回照片”的竞态。
- 图片压缩通过 `compute(processCaptureTask, ...)` 在后台 isolate 执行；拍照原生锁只覆盖 `takePicture` 与读字节，不覆盖压缩和网络请求。
- 未填写 API Key 时默认 DeepSeek 请求会由服务端返回 401，界面显示可读错误；这是有意行为（允许本地无鉴权渠道）。

## 验证方式与当前结果

| 检查 | 命令 | 结果 |
| --- | --- | --- |
| 静态分析 | `flutter analyze` | 通过，无问题 |
| 单元与组件测试 | `flutter test` | 40 个测试全部通过 |
| Android 调试包 | `flutter build apk --debug` | 通过，产出 `build/app/outputs/flutter-apk/app-debug.apk`（首次构建自动安装 CMake 3.22.1，耗时约 5 分钟） |
| Android 发布包 | `flutter build apk --release` | 通过，产出 `build/app/outputs/flutter-apk/app-release.apk`，约 77.8 MB（三 ABI 合一） |

测试覆盖：端点归一化与 JSON 持久化字段、时间格式化、图片压缩尺寸/无效输入、会话存储（缩略图与答案持久化、重启后识别中标记失败、空会话与倒序插入）、OpenAI 兼容请求体与请求头（含流式）、错误状态映射、并发队列（最多 4 个、乱序完成、失败隔离）、设置项与任务提示词存取、首页空状态与新建任务弹层、历史列表与任务回顾。

## 运行说明

> 本机已安装 JDK 21（`C:\Users\Acer\.jdks\jdk-21`），且用户级 `JAVA_HOME` 已指向这里；JDK 21 足够构建本项目。
> 如果当前终端（例如 DSH 会话进程）未继承该环境变量，导致报 `JAVA_HOME is not set`，先在当前终端执行：
> `$env:JAVA_HOME = "C:\Users\Acer\.jdks\jdk-21"`
> 关闭并重新启动 DSH 或新开终端后，通常会自动继承用户级 `JAVA_HOME`。

```powershell
cd C:\Users\Acer\daily\coding\andorid\quick-anwser
flutter pub get
flutter run
```

1. 首次启动进入首页，点击“新建任务”，选择任务提示词卡片（默认预选“识别文字”，可在“设置 → 任务提示词”中增删改），点击“开始拍摄”。
2. 首页“当前模型”胶囊或右上角菜单 →“设置”→“模型配置”，为 DeepSeek 渠道填写 API Key，或添加自定义 OpenAI 兼容渠道。
3. 自定义渠道 Base URL 填到 `/v1` 或直接填完整的 `/chat/completions` 均可。

## 第二阶段候选（本阶段不做）

- 失败照片一键重试、重新识别。
- 相机提示词中途切换（需同步更新进行中的任务状态）。
- 长答案折叠体验。
- 视觉模型 + 文本模型两阶段路由（如需要“先识图再推理”的更复杂场景）。
- 渠道连通性测试、模型列表拉取、配置导入导出与备份。
- 真机多厂商相机兼容性验证、性能与耗电优化、横竖屏/平板适配。
- 无障碍、国际化与更完整的深色模式打磨。
