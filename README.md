# 飞扬娘 · 随身版（Android）

<p align="center">
  <img src="assets/images/app_icon.png" width="132" alt="飞扬娘 Android 图标">
</p>

> 把桌面上的那只飞扬娘装进口袋。**离线本地聊天（轻量 1B / 高性能手机 Gemma 4 E2B 多模态看图）+ 专注番茄钟 + 课表导入/离线课表 + 今日概览 + 应用内更新**，一个全新从零编写的 Flutter Android 应用。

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
  <img src="docs/screenshots/models.png" width="180" alt="模型管理：轻量 1B 与 Gemma 4 E2B 多模态">
  <img src="docs/screenshots/multimodal-chat.png" width="180" alt="Gemma 4 E2B 看图聊天">
  <img src="docs/screenshots/import-online.png" width="180" alt="在线教务导入">
</p>
<p align="center">
  <img src="docs/screenshots/import-json.png" width="180" alt="JSON 粘贴导入预览">
</p>

> 截图由 Flutter golden 在 390×844 手机视口渲染（测试环境用微软雅黑替代 Android 系统中文字体，真机使用系统字体）；多模态聊天的图片与回答是真实主机模型测试内容的界面还原，用于展示布局与配色。

## v1.2.0 新增：高性能手机的多模态档位

- **新增 Gemma 4 E2B 多模态档位**（旗舰/高配手机）
  - 官方 **Gemma 4 E2B Instruct Q4_0** 主模型（`2,841,481,184` 字节）+ **Q8_0 视觉投影器 mmproj**（`557,368,096` 字节），合计 **约 3.17 GB**。
  - 支持**图片 + 文字输入**：看图问答、读题、翻译/识别图中文字；官方 Gemma 4 E2B 是原生多模态模型，本应用接入了图片输入（音频/视频输入尚未接入 UI）。
  - 高性能档使用 4096 上下文，CPU 线程会按设备核心数提升（4–6 线程）；建议 **8 GB+ 内存、arm64-v8a** 的手机，12 GB 更从容，首次加载会比 1B 慢。
- **模型管理升级**
  - 模型面板同时展示 **Gemma 3 1B（轻量纯文字，769 MB）** 与 **Gemma 4 E2B（高性能 · 可看图，约 3.17 GB）**，明确标注大小、能力、内存/存储建议。
  - E2B 下载前二次确认（存储、Wi-Fi、内存要求）；两个文件分别下载、显示进度与当前文件名；支持 **HTTP Range 断点续传**、**SHA-256 校验**、有效文件跳过、校验失败清理、删除已下载模型释放空间。
  - 保留自定义 GGUF 导入；自定义 GGUF 默认作为纯文字模型加载。旧版 `chat.modelPath` 偏好会自动迁移到新档位模型。
- **多模态聊天**
  - 加载 Gemma 4 E2B 后，聊天输入框左侧出现图片按钮，可从系统相册/文件选择器选图（不申请存储/媒体读取权限）。
  - 图片在后台 isolate 中解码、按 EXIF 旋转，缩小到最长边 **1280 px**，重新编码为 JPEG（质量 86），避免大图拖慢手机；原图上限 30 MB。
  - 待发送时显示缩略图、文件名与移除按钮；支持「文字 + 图片」或**仅图片发送**；消息气泡显示所发图片；多模态模型最近 4 条上下文内保留历史图片，可多轮追问。
  - 纯文字 Gemma 3 1B / 自定义 GGUF 发送图片会被明确拒绝，并提示在「本地模型管理」切换到 Gemma 4 E2B 多模态。
- 模型权重托管到与桌面版相同服务器：`https://feiyangup.misakamikoto.com.cn/models/mobile/`（主模型与 mmproj 均已上传并校验公网 Range）。

## 功能

### 1. 本地聊天模型档位（GGUF / llama.cpp）

| 档位 | 模型与文件 | 下载大小 | 输入能力 | 推荐设备 |
|---|---|---|---|---|
| 轻量（默认） | Gemma 3 1B Q4_K_M · `gemma-3-1b-it-Q4_K_M.gguf` | 806,058,400 字节（约 769 MB） | 纯文字；2048 上下文 | 可用内存 2 GB+ 的大多数手机 |
| 高性能 | Gemma 4 E2B · `gemma-4-E2B-it-Q4_0.gguf` + `mmproj-gemma-4-E2B-it-Q8_0.gguf` | 3,398,849,280 字节（3.17 GiB） | **图片 + 文字**；4096 上下文；CPU 多线程 | 建议 8 GB+ 内存、arm64-v8a；可用存储 4 GB+ |

- 通过 [llamadart](https://pub.dev/packages/llamadart) 0.34.0（内置 llama.cpp **v1.2.0** 原生运行时）在 Android 手机上**本地推理**，不需要账号、API Key 或联网推理服务器。
- **流式逐字输出**：每生成一段正文就立即更新回答气泡；可随时停止并保留已显示内容。
- 多轮上下文、清空对话、自定义「性格」（前置提示词，本机持久化）、关闭 thinking、CPU 推理。
- 模型下载：显示总进度、当前文件、速度由网络决定；中断后 `.part` 保留，再点下载会用 Range 从断点继续；每个文件完成后校验 SHA-256；已下载且校验通过的文件不会重复下载。
- 模型管理：加载 / 重新加载 / 卸载 / 删除已下载档位（含 `.part`）；同一时间只加载一个引擎。
- 自定义本地 `.gguf` 仍可通过系统文件选择器导入（纯文字，2048 上下文）；导入文件只存本机应用私有目录。

#### Gemma 4 E2B 模型文件与来源

来源：[ggml-org/gemma-4-E2B-it-GGUF](https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF)（Google Gemma 4 官方权重格式；Q4_0 为官方 QAT 4-bit 量化）。应用实际下载地址为飞扬娘更新服务器（`/models/mobile/`）：

| 文件 | 大小（bytes） | SHA-256 |
|---|---|---|
| `gemma-4-E2B-it-Q4_0.gguf` | 2,841,481,184 | `8e30dff3ac4c8434c49a7036fa15564bdbb6044e42bf04550bf1a096ad7e6a52` |
| `mmproj-gemma-4-E2B-it-Q8_0.gguf` | 557,368,096 | `042cc2561806cd3b5cb5efb25cab76911e3100c43cc09d854904f921924b1429` |

模型权重不随 APK/源码分发；许可为 [Gemma Terms of Use](https://ai.google.dev/gemma/terms)。LLM 在 CPU 上本地推理；图片缩放/OCR 等均在本机完成，图片与对话不上传。模型在内存中的实际占用高于文件大小，长时间看图聊天会发热与耗电，建议插电/高性能手机使用。

### 2. 今日概览

- 角色问候、今日专注轮数/分钟、下一节课与今日课程。
- 快捷开始专注、打开聊天（已加载多模态时显示「本地多模态已就绪」）、查看课表。

### 3. 专注番茄钟

- 15 / 25 / 50 分钟三档专注时长；专注结束自动进入 5 分钟休息并提示；支持暂停/继续、结束本轮、跳过休息。
- 基于绝对结束时间结算：切到后台或锁屏再回来，会按真实时间继续计时；今日统计本机持久化、次日归零。

### 4. 课表与教务导入

- 七日历视图、预置 6 门示例课程、课程增删改（课程名、地点、老师、星期、起止节次 1–12、颜色）、下一节课、恢复示例。
- **导入 → 在线教务**（桌面同款流程）
  - 学号 + 统一认证密码；密码用 SM2 公钥加密后提交到 `id.scu.edu.cn`（HTTPS）；验证码由纯 Dart 的 `scu_ocr_lite` 在本机 OCR 识别。
  - 登录后选择学期 →「拉取课表并预览」→ 确认后「保存导入」。
  - Android 版**不保存教务密码**、无自动续期；每次导入仅本次登录内存使用。川大教务接口由学校维护，如有调整或额外验证，请改用 JSON 或手动导入。
- **导入 → JSON 粘贴**（桌面同款备选方案）
  1. 浏览器登录教务系统 `zhjw.scu.edu.cn`，进入「选课管理 → 本学期课表」。
  2. 按 F12 打开开发者工具，切到 Network（网络），刷新页面或切换学期。
  3. 找到包含 `xkxx` 的响应（如 `calendarSemesterCurriculum` 接口），点击 Response 全选复制。
  4. 粘贴到输入框，点击「校验并预览」，确认无误后「保存导入」。也可「从剪贴板粘贴」。
  - 解析直接移植桌面版 `JwxtScheduleParser`，错误提示同款；导入前必须预览，保存会替换本机旧课表并二次确认。
- 转换：每个「星期 + 节次 + 地点 + 老师」的上课安排转成一条可编辑课表条目，同名课程共用颜色；教学周不参与手机按周显示，超出 1–12 节会明确报错。

### 5. 软件更新（与桌面版同地址）

- 默认服务器 `https://feiyangup.misakamikoto.com.cn`；`我的 → 软件更新` 可修改并持久化地址、恢复默认。
- Android 清单 `https://feiyangup.misakamikoto.com.cn/api/update/android/stable.json` 与桌面共用 Ed25519 密钥 `feiyang-local-v1`（公钥 `e43v4RfO/2xtdhXxGpdnhRxZ1TgckdZzt0SPsfdOXI8=`）；先验签再解析，拒绝被篡改/平台不匹配的清单。
- 应用内下载显示进度，核对 APK 大小与 SHA-256，已下载有效包复用；点「安装更新」拉起 Android 系统安装器，由用户确认覆盖安装（`REQUEST_INSTALL_PACKAGES`，不会静默安装）。
- 更新服务器 **FeiyangUpdateServer 1.0.1**：支持 `/api/update/android/stable.json`、`health.updateAndroid`、Android 清单校验，同时保留 Windows x64/arm64 与 DLC。详见 [docs/UPDATE_SERVER.md](docs/UPDATE_SERVER.md)。

### 6. 我的 / 隐私

- 自定义性格、本地模型管理、软件更新、数据与隐私说明、开源许可与致谢。
- 没有账号系统、广告 SDK 或遥测。

## 下载与安装

- **直接下载 APK（v1.2.0，101.5 MB）**：[FeiyangPet-Android-v1.2.0.apk](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/download/v1.2.0/FeiyangPet-Android-v1.2.0.apk)
- **SHA-256**：`af284dd54a63912338cd49e50102b7d5d114f5c8fd8ba5d96ba71f2aad3f036f`
- 历史版本：[v1.1.0（更新服务器与课表导入）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.1.0)、[v1.0.0](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.0.0)。
- GitHub Releases 提供 release APK（debug keystore 签名，仅用于个人侧载；上架商店前请自行替换正式签名）。
- 要求 **Android 8.0（API 26）及以上，arm64-v8a 真机或 x86_64 模拟器**；APK 只包含 arm64-v8a / x86_64 两套 llama.cpp 原生运行时，不支持 32 位 ARM；**不包含任何模型权重**。
- 首次使用 →「聊天」→「下载 Gemma 3 1B（769 MB）」或「高性能手机：Gemma 4 E2B 多模态」→ 下载后自动加载；也可以导入已有 GGUF。加载 E2B 后输入框左侧会出现选图按钮。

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

- `llamadart` 的 build hook 首次构建时自动下载预编译 llama.cpp 运行时（本机使用 llamadart-native v1.2.0）；不需要本机 NDK/CMake 编译原生推理。本应用只打包 `llama_cpp` 运行时（见 [pubspec.yaml](pubspec.yaml) `hooks.user_defines.llamadart`），不打包 LiteRT-LM。
- 若本机 Gradle 用户目录不可写，可设 `GRADLE_USER_HOME`；首次构建会下载 Gradle 9.5 与 Android Gradle Plugin，耗时取决于网络。
- 图片缩放使用纯 Dart 的 `image` 包在后台 isolate 运行；不引入额外原生图像库。`scu_ocr_lite` 以固定 git ref 引入，OCR 模型 `packages/scu_ocr_lite/assets/model.scuocr` 已打进 APK。
- Windows 模拟器加速需要管理员安装 Android Emulator Hypervisor Driver 或启用 WHPX；没有硬件虚拟化时请用真机 `adb install`。

## 发布 Android 更新与模型

- 用仓库 [tool/publish_android_manifest.py](tool/publish_android_manifest.py) 以桌面同款 Ed25519 私钥签名 Android 清单（私钥不提交、不进 APK）；清单路径 `/api/update/android/stable.json`。
- 大模型文件放到更新服务器 `model_dir` 的 `mobile/` 下（公网 `/models/mobile/<文件名>`）；`ModelFileSpec` 中已写入大小与 SHA-256，客户端会校验并支持 Range 续传。
- 本次模型文件从 ModelScope 官方 `ggml-org/gemma-4-E2B-it-GGUF` 镜像分段下载并校验官方 SHA-256 后复制到共享模型目录；公网已确认 `206 Partial Content` 与大小一致。

## 目录结构

```text
lib/
  main.dart                     应用入口、底部导航与全局状态
  app_theme.dart                深色纸面 + 暖橙主题（与桌面版一致）
  models.dart                   Course / ChatMessage（含图片）/ FocusPhase / 节次时刻与格式化
  model_catalog.dart            模型档位目录：Gemma 3 1B、Gemma 4 E2B 多模态文件/大小/SHA-256
  image_utils.dart              后台 isolate 图片解码、EXIF 旋转、缩放 1280、JPEG 编码
  controllers/
    chat_controller.dart        双档位管理、断点下载与 SHA-256、mmproj 加载、图片预处理、流式多模态生成
    focus_controller.dart       番茄钟状态机、后台时间结算、统计持久化
    schedule_controller.dart    离线课表 CRUD、下一节课、教务 ScheduledCourse → Course 转换
    update_controller.dart      Android 更新：Ed25519 验签、下载/哈希校验/安装器、服务器地址持久化
  schedule/                     从桌面项目移植的纯 Dart 课表逻辑（教务解析、在线登录、OCR 支持）
  pages/                        今日、聊天（含选图/图片气泡）、专注、课表、我的/更新
  schedule_import_sheet.dart    在线教务 / JSON 粘贴导入面板
  update_panel.dart             「我的 → 软件更新」界面与服务器地址弹窗
  chat_sheets.dart              两档模型管理面板（下载/加载/删除）与自定义性格弹窗
  widgets.dart                  通用组件
assets/                         应用图标、飞扬娘角色 WebP、字体
docs/                           UPDATE_SERVER.md、screenshots/
tool/publish_android_manifest.py  Ed25519 签名 Android 更新清单生成器
test/                           34 项单元/Widget/在线服务 mock 测试 + 3 项可选真实环境联调
```

## 测试与验证

- `flutter analyze --no-pub`：**No issues found**
- `flutter test --no-pub`：**34 项通过 + 3 项真实环境联调按环境变量跳过**
  - 原有 26 项：`app_logic_test`（3）、`app_widget_test`（3，含软件更新面板 v1.2.0）、`schedule_import_test`（4）、`schedule_online_service_test`（7，Mock HTTP）、`schedule_import_widget_test`（2）、`update_controller_test`（7）。
  - `multimodal_test.dart`（6）：模型目录文件大小/SHA/URL 与两档字段；图片预处理（1400×900 → 1280 宽 JPEG、小图保持、拒绝无效/空图）；初始化与旧 `chat.modelPath` 迁移、E2B 需 mmproj 齐全；纯文字档拒绝图片、E2B 未加载提示；多文件 E2B 下载从 `.part` 的 `Range: bytes=1300-` 续传、双文件 SHA-256 通过、删除释放；下载内容哈希不符会清理文件并报错。
  - `multimodal_widget_test.dart`（2）：模型面板两端档位、下载前确认（3.17 GB / 8 GB+ / 断点续传说明）；多模态聊天图片消息气泡、待发送缩略图/移除、无文字仅图片发送。
- **真实 Gemma 4 E2B 多模态联调（Windows 主机，设置 `FEIYANG_TEST_MULTIMODAL_ROOT`）通过**：用同一套 `ChatController` + llamadart/llama.cpp CPU 运行时加载真实 Q4_0 主模型 + Q8_0 mmproj（3.1 秒）；对一张包含红圆、蓝方、绿条与文字 “APPLE 42” 的测试图提问，**5 次流式增量刷新、13.2 秒、73 tokens**，中文回答正确识别「红色圆形、蓝色方形、绿色横条、APPLE 42」；追问形状回答「圆、方和条状」；清空后仅发图片也能回答。
- **真实 Gemma 3 1B 联调（Windows 主机，`FEIYANG_TEST_GGUF_PATH`）**：v1.2.0 回归通过——10 次流式增量、约 1.9 秒、58 tokens、多轮与停止/卸载正常。
- **真实更新服务器联调（`FEIYANG_LIVE_UPDATE_TEST=1`）**：用 `UpdateController` 访问 `https://feiyangup.misakamikoto.com.cn`，v1.2.0/3 清单（106,396,536 字节、4 条说明）Ed25519 验签通过 → 完整下载 APK（**407 次进度更新**，约 22 秒）→ 核对大小/SHA-256 → 安装器桩收到文件路径；公网 `health.updateAndroid = 1.2.0/3`，Windows `update = 0.5.4/9` 保持不变。
- **APK 校验**：`aapt2 dump badging` 确认 `com.mrwaaaang.feiyang_pet_android` **v1.2.0（versionCode 3）**，权限仅 `INTERNET` + `REQUEST_INSTALL_PACKAGES`（及 Android 自动生成的动态接收器权限）；`native-code` 仅 `arm64-v8a` / `x86_64`，含两套 ggml/llama/llamadart 原生库与 `scu_ocr_lite` OCR 模型；`apksigner verify` 通过（debug keystore）。
- **公网模型文件**：主模型 `Content-Range: bytes 0-15/2841481184`、mmproj `bytes 0-15/557368096`，均为 HTTP 206/`GGUF` 魔数，Range 可用于断点下载。
- **验证边界**：构建机没有管理员权限启用 Android 模拟器加速，TCG 软件模式无法启动，因此未在 Android 真机/模拟器实际安装或运行 v1.2.0；界面用 Flutter golden 渲染检查。E2B 的加载/生成耗时是在 Windows 主机 CPU 上测得（3.1 秒加载、13.2 秒/73 tokens），**手机的推理速度与内存压力尚未实测**，中低端手机不建议选择 E2B。在线教务只有移植的 Mock HTTP 测试，未用真实川大账号端到端登录。Gemma 4 原生支持音频/视频，但本应用目前只接入图片输入，不提供音频/视频上传 UI。

## 隐私

- 聊天推理在本机进行；模型、对话和图片都不上传到任何服务器。
- 专注记录、课表、性格提示词、更新服务器地址、所选模型档位保存在本机 `SharedPreferences`；模型保存在应用私有支持目录，更新 APK 保存在应用文档目录 `updates/`。
- 只有主动下载模型时访问更新服务器模型路径；只有主动检查/下载更新时访问更新服务器清单；只有主动使用在线教务导入时访问 `id.scu.edu.cn` 与 `zhjw.scu.edu.cn`。教务密码不保存在 Android 版中。
- 选图通过系统文件选择器进行，不申请媒体读取权限；图片先在本地缩放再送入本地模型。无遥测、无广告、无账号。

## 许可与致谢

- 本项目：**AGPL-3.0**（见 [LICENSE](LICENSE)）。
- [llamadart](https://github.com/leehack/llamadart) / [llama.cpp](https://github.com/ggml-org/llama.cpp)：MIT License。
- 推荐模型：**Gemma 3 1B**、**Gemma 4 E2B**（Google，Gemma Terms of Use）；模型权重不随源码/APK 分发。
- 飞扬娘角色形象初稿：**MisakaMikotoOmO**（[misakamikoto.com.cn](http://misakamikoto.com.cn/)）；角色资产来自飞扬娘桌面项目，AGPL-3.0。
- 字体：Chakra Petch、IBM Plex Mono（SIL Open Font License 1.1）。
- 新依赖：`image`（MIT，纯 Dart 图片缩放）；`cryptography` / `dart_sm` / `scu_ocr_lite`（Apache-2.0）；`crypto`（BSD-3-Clause）；`open_filex`（BSD-3-Clause）。
- 更多第三方说明见 [THIRD-PARTY.md](THIRD-PARTY.md)。
