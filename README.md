# 飞扬娘 · 随身版（Android）

<p align="center">
  <img src="assets/images/app_icon.png" width="132" alt="飞扬娘 Android 图标">
</p>

> 把桌面上的那只飞扬娘装进口袋。**离线本地聊天 + 专注番茄钟 + 离线课表 + 今日概览**，一个全新从零编写的 Flutter Android 应用。

这是飞扬娘桌面助手的 Android 姊妹项目，不复用任何 Windows 插件或 `.exe` 运行时，界面为手机竖屏重新设计，延续桌面版的深色纸面 + 暖橙强调色与角色形象。

## 界面预览

<p align="center">
  <img src="docs/screenshots/home.png" width="180" alt="今日">
  <img src="docs/screenshots/chat.png" width="180" alt="聊天">
  <img src="docs/screenshots/focus.png" width="180" alt="专注">
</p>
<p align="center">
  <img src="docs/screenshots/schedule.png" width="180" alt="课表">
  <img src="docs/screenshots/profile.png" width="180" alt="我的">
</p>

> 截图由 Flutter golden 在 390×844 手机视口渲染（测试环境用微软雅黑替代 Android 系统中文字体，真机使用系统字体），用于展示界面布局与配色。

## 功能

### 1. 真实离线本地聊天（GGUF / llama.cpp）

- 通过 [llamadart](https://pub.dev/packages/llamadart)（内置 llama.cpp 原生运行时）在 Android 手机 CPU 上**本地推理**，不需要账号、API Key 或联网服务器。
- 推荐模型：**Gemma 3 1B Q4_K_M**（约 769 MB）。应用内一键下载（带进度与断点重下前的完整性检查），下载后保存到应用私有目录，之后可完全断网聊天。
- 支持**导入本地 `.gguf` 文件**（系统文件选择器），也可以用任意 Gemma / Qwen / SmolLM 等 llama.cpp 兼容 GGUF（具体对话效果取决于模型自带的聊天模板）。
- **流式逐字输出**：模型每生成一段正文就立即更新回答气泡，不用等整段结束；可随时点击停止并保留已显示内容。
- 支持多轮上下文、清空对话、自定义「性格」（前置提示词，本机持久化）、思考型模型关闭 thinking、CPU 4 线程 / 2048 上下文 / 最多 512 输出 token。
- 对话历史和模型都只保存在本机；卸载或清除应用数据会一并移除。

### 2. 今日概览

- 角色问候、今日专注轮数/分钟、下一节课与今日课程。
- 快捷开始专注、打开聊天、查看课表。

### 3. 专注番茄钟

- 15 / 25 / 50 分钟三档专注时长。
- 专注结束自动进入 5 分钟休息并播放提示；支持暂停/继续、结束本轮、跳过休息。
- 基于绝对结束时间结算：切到后台或锁屏再回来，会按真实时间继续计时，不会“偷跑”或丢秒。
- 今日完成轮数与专注分钟数本机持久化，次日自动归零。

### 4. 离线课表

- 七日历视图，一键查看每天课程；今日课程按时间显示进行中。
- 首次打开预置 6 门示例课程，可点击任意课程**编辑/删除**，或点右上角「添加」新增课程。
- 字段：课程名、地点、老师、星期、起止节次（12 节标准时段）、颜色标记。
- 数据以 JSON 保存在本机 `SharedPreferences`，重启保留，可恢复示例课表。

### 5. 我的 / 隐私

- 自定义性格、本地模型管理、离线与隐私说明、开源许可与致谢。
- 没有账号系统、广告 SDK 或遥测；只有下载模型时访问你配置的模型地址。

## 下载与安装

- **直接下载 APK（v1.0.0，98.3 MB）**：[FeiyangPet-Android-v1.0.0.apk](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/download/v1.0.0/FeiyangPet-Android-v1.0.0.apk)
- **SHA-256**：`364723becd9c74c3e60feec941a9ecfb90db9980775715c48499227fdaaf56db`
- GitHub Releases 提供 release APK（debug keystore 签名，仅用于个人侧载；上架商店前请自行替换正式签名）。
- 要求 **Android 8.0（API 26）及以上，arm64-v8a 真机或 x86_64 模拟器**；APK 只包含 arm64-v8a / x86_64 两套 llama.cpp 原生运行时（不包含 769 MB 模型权重），不支持 32 位 ARM。
- 首次打开 → 聊天页 → 「下载 Gemma 3 1B（769 MB）」或右上角模型图标 → 下载并自动加载。也可以提前把 `.gguf` 拷到手机后「导入 GGUF」。
- 模型较大，建议可用内存 2 GB 以上；低内存设备可导入更小的 135M/360M 级 GGUF 模型。

## 构建

环境：Flutter 3.50.3（Dart 3.14.3）、JDK 21、Android SDK Platform 35/36、Android Build-Tools。

```powershell
cd feiyang_pet_android
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --release --target-platform android-arm64,android-x64
# 产物：build/app/outputs/flutter-apk/app-release.apk
```

- `llamadart` 的 build hook 会在首次构建时自动下载对应平台的预编译 llama.cpp 运行时，不需要本机 NDK/CMake 编译。本应用只打包 `llama_cpp` 运行时（见 [pubspec.yaml](pubspec.yaml) 的 `hooks.user_defines.llamadart`），不打包 LiteRT-LM。
- 若本机 Gradle 用户目录不可写，可设置 `GRADLE_USER_HOME` 指向可写目录；首次构建会下载 Gradle 9.5 与 Android Gradle Plugin，耗时取决于网络。
- Windows 模拟器加速需要管理员安装 Android Emulator Hypervisor Driver 或启用 WHPX；没有硬件虚拟化的环境会非常慢/无法可靠启动模拟器，此时请使用真机 `adb install`。

## 默认推荐模型

| 项 | 值 |
|---|---|
| 名称 | Gemma 3 1B Instruct · Q4_K_M |
| 大小 | 806,058,400 bytes（约 768.7 MB） |
| SHA-256 | `2f8c3d137f2496dcb4019e17a50f2974b89c1be1a742db3c80cc86f91cafeeef` |
| 默认下载地址 | `https://feiyangup.misakamikoto.com.cn/models/mobile/gemma-3-1b-it-Q4_K_M.gguf` |
| 许可 | [Gemma Terms of Use](https://ai.google.dev/gemma/terms)，模型权重不随源码/APK 分发 |

模型存放在自建更新服务器的共享模型目录（`/models/mobile/`），可被替换为你自己的 HTTPS 地址或直接导入本地 GGUF。应用不内置任何模型权重。

## 目录结构

```text
lib/
  main.dart                     应用入口、底部导航与全局状态
  app_theme.dart                深色纸面 + 暖橙主题（与桌面版一致）
  models.dart                   Course / ChatMessage / FocusPhase / 节次时刻与格式化
  controllers/
    chat_controller.dart        llamadart 模型下载/导入/加载、流式生成、停止、性格持久化
    focus_controller.dart       番茄钟状态机、后台时间结算、统计持久化
    schedule_controller.dart    离线课表 CRUD 与持久化、下一节课计算
  pages/
    home_page.dart              今日概览
    chat_page.dart              聊天 UI（流式气泡、双回车发送、停止）
    focus_page.dart             专注番茄钟
    schedule_page.dart          周课表与增删改
    profile_page.dart           我的 / 隐私 / 开源
  chat_sheets.dart              模型管理底部面板、自定义性格弹窗
  widgets.dart                  卡片/标题/标签/角色图等通用组件
assets/
  images/                       应用图标与飞扬娘角色 WebP
  fonts/                        Chakra Petch / IBM Plex Mono（SIL OFL）
test/                           单元与 Widget 测试（6 项）+ 可选真实模型联调
```

## 测试与验证

- `flutter analyze --no-pub`：**No issues found**
- `flutter test --no-pub`：**6 项全部通过 + 1 项真实模型联调按环境变量跳过**
  - `app_logic_test.dart`：节次/容量格式、示例课表/下一节课/增删改持久化、番茄钟完成/暂停/后台时间结算/统计/中途结束不计数。
  - `app_widget_test.dart`：手机尺寸启动与五 Tab 导航、聊天空态与模型下载入口、专注开始/暂停、课表切换星期。
- **真实 llamadart / llama.cpp 联调**：`test/live_chat_controller_test.dart` 在 Windows 主机加载真实的 Gemma 3 1B GGUF（与 Android 同一套 `ChatController` + llamadart API + llama.cpp 运行时），验证真实流式逐字刷新（首次回答 10 次增量刷新、约 1.7 秒、51 tokens）、多轮上下文、手动停止保留已显示文本并标「已停止」、卸载释放模型。
- Release APK 由 `flutter build apk --release` 产出；当前构建机未启用硬件虚拟化（无管理员权限安装模拟器加速驱动，模拟器 TCG 软件模式也无法完成启动），因此截图使用 Flutter golden 渲染，Android 真机/模拟器上的界面与原生运行时打包留给有硬件虚拟化的环境或真机验证。应用内所有页面、状态逻辑和模型下载/加载代码已通过编译与主机测试。

## 隐私

- 聊天推理在本机进行；模型与对话不上传到任何服务器。
- 专注记录、课表、性格提示词保存在本机 `SharedPreferences`；模型保存在应用私有支持目录。
- 仅在你主动下载推荐模型时通过 HTTPS 访问模型地址；无遥测、无广告、无账号。

## 许可与致谢

- 本项目：**AGPL-3.0**（见 [LICENSE](LICENSE)）。
- [llamadart](https://github.com/leehack/llamadart) / [llama.cpp](https://github.com/ggml-org/llama.cpp)：MIT License，本应用通过 llamadart 使用其预编译运行时。
- 推荐模型：**Gemma 3 1B**（Google，Gemma Terms of Use）。
- 飞扬娘角色形象初稿：**MisakaMikotoOmO**（[misakamikoto.com.cn](http://misakamikoto.com.cn/)）；角色资产来自飞扬娘桌面项目，遵循 AGPL-3.0。
- 字体：Chakra Petch、IBM Plex Mono（SIL Open Font License 1.1）。
- 更多第三方说明见 [THIRD-PARTY.md](THIRD-PARTY.md)。
