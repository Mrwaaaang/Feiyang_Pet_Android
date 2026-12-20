# 飞扬娘 · 随身版（Android）

<p align="center">
  <img src="assets/images/app_icon.png" width="132" alt="飞扬娘 Android 图标">
</p>

> 把桌面上的那只飞扬娘装进口袋。**离线本地聊天 + 专注番茄钟 + 课表导入/离线课表 + 今日概览 + 应用内更新**，一个全新从零编写的 Flutter Android 应用。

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
  <img src="docs/screenshots/update.png" width="180" alt="软件更新">
</p>
<p align="center">
  <img src="docs/screenshots/import-online.png" width="180" alt="在线教务导入">
  <img src="docs/screenshots/import-json.png" width="180" alt="JSON 粘贴导入预览">
</p>

> 截图由 Flutter golden 在 390×844 手机视口渲染（测试环境用微软雅黑替代 Android 系统中文字体，真机使用系统字体），用于展示界面布局与配色。

## v1.1.0 新增

- **应用内更新：与桌面版同地址的更新服务器**
  - 默认服务器 `https://feiyangup.misakamikoto.com.cn`（与桌面版相同），`我的 → 软件更新` 可修改并持久化地址、恢复默认。
  - 清单 `/api/update/android/stable.json` 与桌面共用同一把 Ed25519 钥匙（`keyId = feiyang-local-v1`）；客户端先验签再解析，拒绝被篡改/平台不匹配的清单。
  - 发现新版本后可应用内下载，显示进度，校验 APK 大小与 SHA-256；已下载且校验通过的包会复用；点「安装更新」拉起 Android 系统安装器，由用户确认覆盖安装。
- **课表导入：参考桌面版方法**
  - 「课表」右上角新增「导入」：**在线教务**（川大统一认证，HTTPS + SM2 加密密码、本机 OCR 识别验证码、按学期拉取并预览）和 **JSON 粘贴**（教务 `xkxx` 数据，四步导出说明、从剪贴板粘贴、校验预览、确认替换）。
  - 复用桌面版 `JwxtScheduleParser` 的解析与报错规则；Android 默认不保存教务密码，仅在本次登录内存中使用。
  - 导入前必须先校验/拉取预览；保存时用导入课表替换本机旧课表并二次确认。

## 功能

### 1. 真实离线本地聊天（GGUF / llama.cpp）

- 通过 [llamadart](https://pub.dev/packages/llamadart)（内置 llama.cpp 原生运行时）在 Android 手机 CPU 上**本地推理**，不需要账号、API Key 或联网服务器。
- 推荐模型：**Gemma 3 1B Q4_K_M**（约 769 MB）。应用内一键下载（带进度与完整性检查），下载后保存到应用私有目录，之后可完全断网聊天。
- 支持**导入本地 `.gguf` 文件**（系统文件选择器），也可以用任意 Gemma / Qwen / SmolLM 等 llama.cpp 兼容 GGUF（具体对话效果取决于模型自带的聊天模板）。
- **流式逐字输出**：模型每生成一段正文就立即更新回答气泡，不用等整段结束；可随时点击停止并保留已显示内容。
- 支持多轮上下文、清空对话、自定义「性格」（前置提示词，本机持久化）、思考型模型关闭 thinking、CPU 4 线程 / 2048 上下文 / 最多 512 输出 token。
- 对话历史和模型只保存在本机；卸载或清除应用数据会一并移除。

### 2. 今日概览

- 角色问候、今日专注轮数/分钟、下一节课与今日课程。
- 快捷开始专注、打开聊天、查看课表。

### 3. 专注番茄钟

- 15 / 25 / 50 分钟三档专注时长。
- 专注结束自动进入 5 分钟休息并播放提示；支持暂停/继续、结束本轮、跳过休息。
- 基于绝对结束时间结算：切到后台或锁屏再回来，会按真实时间继续计时，不会“偷跑”或丢秒。
- 今日完成轮数与专注分钟数本机持久化，次日自动归零。

### 4. 课表与教务导入

- 七日历视图，一键查看每天课程；今日课程按时间显示进行中。
- 首次打开预置 6 门示例课程，可点击任意课程**编辑/删除**，或点右上角「添加」新增课程。
- 字段：课程名、地点、老师、星期、起止节次（12 节标准时段）、颜色标记。
- **导入 → 在线教务**（桌面版同款流程）
  - 学号 + 统一认证密码登录；密码用 SM2 公钥加密后提交到 `id.scu.edu.cn`（HTTPS），验证码由纯 Dart 的 `scu_ocr_lite` 在本机 OCR 识别。
  - 登录成功后选择学期，点「拉取课表并预览」，确认课程后点「保存导入」。
  - Android 版**不会保存教务密码**、没有自动续期；每次导入仅本次登录使用。桌面版 Windows 凭据管理器保存逻辑未移植。
  - 川大教务/统一认证接口由学校维护，如接口调整或需要额外验证，请改用 JSON 粘贴导入。请遵守学校系统使用规定。
- **导入 → JSON 粘贴**（桌面版备选方案）
  1. 浏览器登录教务系统 `zhjw.scu.edu.cn`，进入「选课管理 → 本学期课表」。
  2. 按 F12 打开开发者工具，切到 Network（网络），刷新页面或切换学期。
  3. 找到包含 `xkxx` 的响应（如 `calendarSemesterCurriculum` 接口），点击 Response 全选复制。
  4. 粘贴到输入框，点击「校验并预览」，确认无误后「保存导入」。
  - 也支持「从剪贴板粘贴」；解析错误会显示桌面同款提示，例如「内容不是有效的 JSON。」「未找到课程数据 xkxx。」。
- **转换规则**：桌面版 `ScheduledCourse` 的每个上课安排（星期 + 起止节次 + 地点 + 老师）转为一条可编辑的手机课表条目；同一门课的多次上课共用颜色。教学周/学期信息不参与手机版按周显示；超出 1–12 节范围的安排会给出明确错误，不会悄悄丢弃。导入会替换当前课表并再次确认。
- 数据以 JSON 保存在本机 `SharedPreferences`，重启保留，可恢复示例课表。

### 5. 软件更新（与桌面版同地址）

- 默认服务器：`https://feiyangup.misakamikoto.com.cn`
- Android 清单：`https://feiyangup.misakamikoto.com.cn/api/update/android/stable.json`
- 清单封装 `{schema, keyId, payload, signature}`，Ed25519 公钥与桌面版完全相同：
  `e43v4RfO/2xtdhXxGpdnhRxZ1TgckdZzt0SPsfdOXI8=`（`feiyang-local-v1`）。
- 客户端验证签名后解析 Android 清单（`platform=android`、版本、构建号、更新说明、APK URL / 大小 / SHA-256）。
- 下载文件保存在应用文档目录 `updates/FeiyangPet-Android-v<版本>.apk`，支持进度显示、大小与 SHA-256 校验、错误清理 `.part`、复用已下载的有效 APK。
- 安装时通过 Android 系统安装器；清单声明 `REQUEST_INSTALL_PACKAGES` 权限，但不会静默安装，用户需在系统界面确认并允许「安装未知应用」。
- 更新服务器已升级到 **v1.0.1**：新增 `/api/update/android/stable.json` 路由、`health.updateAndroid`、Android 清单数据校验；原有 Windows x64/arm64 更新与 DLC 接口保持不变。详见 [docs/UPDATE_SERVER.md](docs/UPDATE_SERVER.md)。

### 6. 我的 / 隐私

- 自定义性格、本地模型管理、软件更新、离线与隐私说明、开源许可与致谢。
- 没有账号系统、广告 SDK 或遥测。

## 下载与安装

- **直接下载 APK（v1.1.0，101.1 MB）**：[FeiyangPet-Android-v1.1.0.apk](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/download/v1.1.0/FeiyangPet-Android-v1.1.0.apk)
- **SHA-256**：`aab15a4b7831e028e9d4f4f46fbd8994712a653b49e586f6433c20fdd1b0d574`
- 上一版 v1.0.0 仍可在 [v1.0.0 Release](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.0.0) 获取。
- GitHub Releases 提供 release APK（debug keystore 签名，仅用于个人侧载；上架商店前请自行替换正式签名）。
- 要求 **Android 8.0（API 26）及以上，arm64-v8a 真机或 x86_64 模拟器**；APK 只包含 arm64-v8a / x86_64 两套 llama.cpp 原生运行时（不包含 769 MB 模型权重），不支持 32 位 ARM。
- 首次打开 → 聊天页 → 「下载 Gemma 3 1B（769 MB）」或右上角模型图标 → 下载并自动加载。也可以提前把 `.gguf` 拷到手机后「导入 GGUF」。
- 模型较大，建议可用内存 2 GB 以上；低内存设备可导入更小的 135M/360M 级 GGUF 模型。

## 更新服务器发布

本仓库的 [tool/publish_android_manifest.py](tool/publish_android_manifest.py) 用桌面版相同的 Ed25519 私钥给 Android 更新清单签名（私钥不提交、不随 APK 分发）：

```powershell
python tool/publish_android_manifest.py `
  --apk dist/FeiyangPet-Android-v1.1.0.apk `
  --version 1.1.0 --build 2 --min-supported 1 `
  --notes-file release-notes.txt `
  --private-key ..\.tools\update-keys\ed25519_private.key `
  --output dist/android-stable.json
```

然后把清单放到更新服务器 `data/update/android/stable.json`，APK 放到清单 `package.url` 对应的 `data/files/...` 路径并重启/使用支持 Android 路由的 `FeiyangUpdateServer` v1.0.1。客户端默认请求 `.../api/update/android/stable.json`，验签后比对 `build` 与当前构建号（`1.1.0+2`）。密钥轮换时可同时替换清单的 `keyId` 签名与客户端 `update_controller.dart` 的公钥表。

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
- `scu_ocr_lite` 以固定 git ref 引入，纯 Dart OCR 模型 `packages/scu_ocr_lite/assets/model.scuocr` 已打进 APK。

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
    schedule_controller.dart    离线课表 CRUD、下一节课、教务 ScheduledCourse → 手机 Course 转换与替换导入
    update_controller.dart      Android 更新：Ed25519 验签、下载/哈希校验/安装器、服务器地址持久化
  schedule/                     从桌面项目移植的纯 Dart 课表逻辑：JwxtScheduleParser、ScheduledCourse、ScuOnlineScheduleService、ExamInfo
  pages/
    home_page.dart              今日概览
    chat_page.dart              聊天 UI（流式气泡、双回车发送、停止）
    focus_page.dart             专注番茄钟
    schedule_page.dart          周课表、增删改与「导入」入口
    profile_page.dart           我的 / 软件更新 / 隐私 / 开源
  schedule_import_sheet.dart    在线教务 / JSON 粘贴导入面板
  update_panel.dart             「我的 → 软件更新」界面与服务器地址弹窗
  chat_sheets.dart              模型管理底部面板、自定义性格弹窗
  widgets.dart                  卡片/标题/标签/角色图等通用组件
assets/                         应用图标、飞扬娘角色 WebP、Chakra Petch / IBM Plex Mono 字体
docs/
  UPDATE_SERVER.md              Android 更新清单格式、服务器路由与发布步骤
  screenshots/                  golden 渲染的界面预览
tool/
  publish_android_manifest.py   Ed25519 签名 Android 更新清单生成器
test/                           26 项单元/Widget/在线服务 mock 测试 + 2 项可选真实环境联调
```

## 测试与验证

- `flutter analyze --no-pub`：**No issues found**
- `flutter test --no-pub`：**26 项通过 + 2 项真实环境联调按环境变量跳过**
  - `app_logic_test.dart`（3）：节次/容量格式、示例课表/下一节课/增删改持久化、番茄钟完成/暂停/后台结算/统计。
  - `app_widget_test.dart`（3）：手机尺寸启动与五 Tab、聊天空态、专注开始/暂停、课表切换、我的 → 软件更新面板（版本/服务器/检查入口）。
  - `schedule_import_test.dart`（4）：桌面 `JwxtScheduleParser` 解析与拒绝无效数据、`ScheduledCourse → Course` 转换/替换/持久化、超出 1–12 节报错。
  - `schedule_online_service_test.dart`（7，移植自桌面版）：学期选项解析、SSO Cookie 隔离与本地 OCR、验证码重试上限、账号密码错误不重复 OCR、会话失效自动续登一次、连续三次续期失败关闭自动续期；均使用 Mock HTTP。
  - `schedule_import_widget_test.dart`（2）：在线导入入口与密码不保存提示、JSON 校验预览 → 确认替换并持久化、无效 JSON 不改动课表/保存按钮禁用。
  - `update_controller_test.dart`（7）：默认与桌面同地址、地址规范化/保存/恢复默认、Ed25519 验签清单、发现新版本、流式进度、下载/大小/SHA-256 校验、复用已下载有效 APK、调用安装器；被篡改签名拒绝、平台不匹配/HTTP 错误拒绝、SHA 不符清理 `.part`、下载 HTTP 失败报错。
  - `live_chat_controller_test.dart`（设置 `FEIYANG_TEST_GGUF_PATH` 后运行）：在 Windows 主机加载真实 Gemma 3 1B GGUF，经同一套 `ChatController` + llamadart/llama.cpp 验证 10 次增量刷新（约 1.7 秒、51 tokens）、多轮上下文、手动停止保留文本并标「已停止」、卸载。
  - `live_update_server_test.dart`（设置 `FEIYANG_LIVE_UPDATE_TEST=1` 后运行）：用应用 `UpdateController` 访问真实 `https://feiyangup.misakamikoto.com.cn`：清单 Ed25519 验签通过（v1.1.0/build 2 / 106,002,908 bytes / 4 条说明）→ 下载完整 APK → 收到 406 次进度更新 → 校验大小与 SHA-256 → 安装器桩收到文件路径，全程约 24 秒。
- **APK 校验**：`aapt2 dump badging` 确认 `com.mrwaaaang.feiyang_pet_android` v1.1.0（versionCode 2），仅 `INTERNET` + `REQUEST_INSTALL_PACKAGES`（及 Android 自动生成的动态接收器权限）；`native-code` 仅 `arm64-v8a` / `x86_64`，含两套 ggml/llama/llamadart 原生库与 `scu_ocr_lite` OCR 模型；`apksigner verify` 通过（debug keystore）。
- **更新服务器联调**：Android 清单用与桌面相同的私钥签名，公钥与签名字节校验；清单与 APK 上传到 `https://feiyangup.misakamikoto.com.cn` 后验证 `serverVersion = 1.0.1`、`health.updateAndroid = 1.1.0/2`、`/api/update/android/stable.json` HTTP 200 / `UpdateController` 真实 HTTPS 验签与完整 APK 下载通过，Windows `update = 0.5.4/9`、`dlcPacks = 10` 保持不变。
- **验证边界**：构建机没有管理员权限启用模拟器硬件加速驱动，TCG 软件模拟无法完成启动，因此未在 Android 真机/模拟器上实际安装 v1.1.0；界面用 Flutter golden 渲染检查。在线教务流程用移植自桌面的 Mock HTTP 测试验证，没有用真实川大账号在构建机做端到端登录。首次真机使用在线教务如遇到学校接口变化，请改用 JSON/手动导入并把错误反馈。

## 隐私

- 聊天推理在本机进行；模型与对话不上传到任何服务器。
- 专注记录、课表、性格提示词、更新服务器地址保存在本机 `SharedPreferences`；模型保存在应用私有支持目录，更新 APK 保存在应用文档目录 `updates/`。
- 只有主动下载推荐模型时访问模型地址；只有主动检查/下载更新时访问更新服务器；只有主动使用在线教务导入时访问 `id.scu.edu.cn` 与 `zhjw.scu.edu.cn`。教务密码不保存在 Android 版中。
- 无遥测、无广告、无账号。

## 许可与致谢

- 本项目：**AGPL-3.0**（见 [LICENSE](LICENSE)）。
- [llamadart](https://github.com/leehack/llamadart) / [llama.cpp](https://github.com/ggml-org/llama.cpp)：MIT License，本应用通过 llamadart 使用其预编译运行时。
- 推荐模型：**Gemma 3 1B**（Google，Gemma Terms of Use）。
- 飞扬娘角色形象初稿：**MisakaMikotoOmO**（[misakamikoto.com.cn](http://misakamikoto.com.cn/)）；角色资产来自飞扬娘桌面项目，遵循 AGPL-3.0。
- 字体：Chakra Petch、IBM Plex Mono（SIL Open Font License 1.1）。
- 新依赖：`cryptography` / `dart_sm` / `scu_ocr_lite`（Apache-2.0）、`crypto`（BSD-3-Clause）、`open_filex`（BSD-3-Clause）。
- 更多第三方说明见 [THIRD-PARTY.md](THIRD-PARTY.md)。
