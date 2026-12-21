# 飞扬娘 · 随身版（Android）

<p align="center">
  <img src="assets/images/app_icon.png" width="132" alt="飞扬娘 Android 图标">
</p>

> 把桌面上的那只飞扬娘装进口袋。**离线本地聊天（轻量 1B / 高性能手机 Gemma 4 E2B 多模态看图）+ 专注番茄钟 + 课表导入/离线课表 + 今日概览 + 应用内更新**，一个全新从零编写的 Flutter Android 应用。

这是飞扬娘桌面助手的 Android 姊妹项目，不复用任何 Windows 插件或 `.exe` 运行时。v1.3.0 起界面采用 **fy-ui「飞扬工业风」**：浅/深纸面、单一强调红、对角双切角、宽拉丁眉标 + 粗中文、等宽真实数字、1px 细线分区、40px 方格底纹与短促机械动效；参考 [gkxqh/fy-ui](https://github.com/gkxqh/fy-ui) 的界面设计 skill 与其 Flutter 实现 [gkxqh/foc_app](https://github.com/gkxqh/foc_app)。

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

> 截图由 Flutter golden 在 390×844 手机视口渲染（测试环境用微软雅黑替代 Android 系统中文字体，真机使用系统字体）；多模态聊天的图片与回答是真实主机模型测试内容的界面还原，用于展示布局与配色。所有截图均为 fy-ui 工业风主题。

## v1.3.7 修复手机聊天实测报错：搜索资料超长 & 连续 user 消息

- **搜索上下文预算**：Gemma 3 1B 在手机上的上下文窗口为 2048 tokens，联网搜索抓取 5 条来源 + 页面正文后直接注入会超出窗口（`Tokenization failed or prompt too long`）。现在按模型上下文与最大生成 tokens 动态计算资料预算（Gemma 3 1B 约 600–700 字符），只注入紧凑的资料节选（标题/URL/短摘要/短正文），放不下的来源改为回答末尾仅列出来源；同时按剩余预算裁剪最旧的历史对话对，搜索资料优先于旧历史，保留本轮问题和回答空间。
- **失败历史严格交替**：生成失败/取消可能留下没有 assistant 回复的 user 消息，下一次发送时 Gemma 模板报 `Conversation roles must alternate user/assistant/user/assistant/...`。发送前新增历史规范化：连续同角色合并（重复重试的相同问题去重为一条、不同问题用空行拼接）、空 assistant 丢弃、开头孤立 assistant 丢弃，保证 history 严格 user/assistant 交替并以 user 结尾。
- 验证：`flutter analyze --no-pub` 零问题；`flutter test --no-pub` **56 项通过 + 3 项真实环境联调跳过**（新增 `chat_history_alternation_test.dart` 4 项：重复 user 去重合并、连续不同 user 合并、丢弃空/孤立 assistant、正常历史不变）；release APK 构建成功。v1.3.7+11 APK：`106,394,528` 字节，SHA-256 `87b8934fe35588a03b901922db22946217663b8e7ce79091a1f0484747cbb7fd`。

## v1.3.6 多模态图片输入前自动转换 HEIC/HEIF

- **支持苹果高效格式 HEIC/HEIF**：选取图片后、送入 Gemma 4 E2B 多模态模型前，先由 Android 原生 `ImageDecoder`（Android 9+，低版本回退 `BitmapFactory`）把 HEIC/HEIF 解码并重新编码为 JPEG；随后沿用既有缩放/旋转/质量 86 流程，最长边 ≤1280。模型始终只收到 JPEG 字节，不再因为 HEIC 报「无法识别图片」。
- 纯 Dart `image` 包无法解码 HEIC，因此新增 `lib/heic_converter.dart` 与 `MainActivity.kt` 的 `com.mrwaaaang.feiyang_pet_android/heic` 原生通道（`convertToJpeg`）；自动按扩展名 `.heic/.heif` 或 `ftyp` 品牌 `heic/heix/hevc/hevx/heim/heis/hevm/hevs/mif1/msf1` 识别，普通 JPG/PNG/WebP 直接走原流程不额外转换。
- 设备没有 HEIC 解码能力时给出可读提示，不崩溃；文件仍可正常选择（系统图片选择器 `image/*`）。
- 验证：`flutter analyze --no-pub` 零问题；`flutter test --no-pub` **52 项通过 + 3 项真实环境联调跳过**（新增 `heic_converter_test.dart` 2 项：HEIC 扩展名/ftyp 识别、无原生通道时可读降级）；release APK 构建成功（含 Kotlin 原生通道编译）。v1.3.6+10 APK：`106,394,528` 字节，SHA-256 `2dc0221e63ff99b5140370c787ef3458731bda87f1afa3aa7b212a392a4e80b6`。

## v1.3.5 联网搜索开关直接放进聊天主界面

- **主界面直接开关**：对话输入区上方新增 `FySwitch` 开关与状态文案「联网搜索已开启 · 自动选择提供方 / 已关闭 · 纯本地回答」，点一下立即开/关并保存本机，不再需要打开独立页面或设置面板；聊天页标题下保留只读的搜索状态（正在搜索/已联网搜索/错误/已关闭）。
- 高级搜索配置（提供方 auto/Bing/DuckDuckGo/SearXNG/Tavily/Brave、触发策略、SearXNG 地址、API Key）仍通过开关右侧的小型 `tune` 图标按需打开底部面板，不打扰日常使用。
- 验证：`flutter analyze --no-pub` 零问题；`flutter test --no-pub` **50 项通过 + 3 项真实环境联调跳过**。v1.3.5+9 APK：`106,394,528` 字节，SHA-256 `1fbb414f251f0198ad89cd2d0b7793bba32bc7059c20af42e09472c5a6bf4ea3`。

## v1.3.4 手机聊天也支持通用联网搜索

- **与桌面聊天插件同一套通用搜索架构**（纯 Dart `lib/web_search.dart`，不依赖手机原生库或模型 tool calling）：
  - 默认 `bing` 免密钥（`cn.bing.com`，桌面 UA）；可选 `duckduckgo`、`searxng`（自托管 JSON）、`tavily`、`brave`；`auto` 按已配置的 Key/URL 自动选择（searxng > tavily > brave > bing）。
  - 触发策略 `auto`（闲聊/创作/改写不搜，事实与实时问题自动搜并清理问句，如「四川大学官网是什么？请给出链接」→「四川大学官网」）、`always`、`command`（仅 `/search`、`/搜索`、`搜索：` 等显式命令）。
  - 可抓取前 N 个结果正文节选；只访问公网地址，拒绝 localhost/私网/保留地址；失败只提示并降级为本地回答，不阻断对话。
- **模型无关 RAG**：`ChatController.sendMessage` 在推理前把搜索资料注入 system 提示词，流式回答结束后在气泡末尾追加来源列表，并在 meta 记录「已联网搜索 · N 个来源」；标题下显示搜索状态与提供方。
- **可配置设置面板**：点对话页标题下的「联网搜索 / … · 点此设置」打开底部面板：总开关、提供方、触发策略、SearXNG 地址、Tavily/Brave API Key；保存到本机 SharedPreferences（`chat.webSearch*`），密钥不上传、不内置。
- **隐私**：只把查询词/抓取请求发给所选搜索服务与结果站点；本地对话历史与模型推理仍只在手机；不搜索密码等敏感内容。
- 验证：`flutter analyze --no-pub` 零问题；**50 项通过 + 3 项真实环境联调跳过**（新增 `web_search_test.dart` 6 项：触发策略与问句清理、提供方解析、Bing HTML/上下文/来源、DDG/SearXNG/Tavily/Brave 适配、失败降级、配置保存）；Dart 真实联网检索「四川大学官网」0.45s 返回 5 条并抓取首条正文。v1.3.4+8 APK：`106,394,528` 字节，SHA-256 `e4969c97ef4300036b50597de43ee38c42ad496bce00c399b447b89c534caa24`。

## v1.3.3 课表按结课时间显示当日课表

- **教务导入不再丢弃教学周**：每条「星期+节次+地点」安排都会保存对应的 `weeks`（升序去重、持久化）；旧版本保存的课程没有教学周仍兼容读取。
- **课表页新增「开学日期」**：在课表页顶部提示条点「设置/修改」，选择学期开始日期（本机持久化）；按与桌面版一致的「周日换周」换算教学周，提示条会显示当前第几教学周。
- **当日课表按教学周/结课时间过滤**：
  - 首页「今日课程 · 门」、今日课程列表、「下一节 / 今日已下课 / 今天没课」与专注页快捷信息全部使用 `coursesForDate()`，只显示当天仍在上课的课程；
  - 导入课程在结课周之后自动从当日课表隐藏；学期开始前不显示导入课程；
  - 手工添加/示例课程没有教学周，保持「每周都上」；旧数据（无 `weeks`）或尚未设置开学日期时回退为原来的按星期显示，并在课表页提示设置开学日期。
- **课表卡片显示教学周与结课日期**（如「第 1–16 周 · 结课 6月24日」）；课程编辑器保留导入课程的教学周只读说明。
- **升级后请操作一次**：在课表页设置「开学日期」，并重新导入一次教务课表（旧版本已保存的课程没有教学周，无法补回每门课的结课周）。
- 验证：`flutter analyze --no-pub` 零问题；`flutter test --no-pub` **44 项通过 + 3 项真实环境联调跳过**（新增 `schedule_end_time_test.dart` 4 项：教学周解析/持久化、开学日期→教学周与结课日期、下一节/今日过滤与持久化、导入保留教学周；`schedule_import_test.dart` 增加 weeks 断言）。v1.3.3+7 APK：`106,263,316` 字节，SHA-256 `7c289fbd0245b54ce278cf79c35443e4287644d4d1b4b0fe648743dab3ecf10f`。

## v1.3.2 动效回归：每次进入都有编排，页面不再静态

- 修完 v1.3.1 的闪动后去掉得太狠：切标签不再重建/重播，今日与课表的逐行动效也被删，结果页面只在首次打开动一下，之后切来切去像静态界面。本版在不重建任何页面 State 的前提下，把分块入场、数字落定、逐行亮起和快门重新编排回来。
- **`FyMotionScope` + 每页激活 epoch**
  - 每个底部标签页有独立的 `ValueNotifier<int>`；当标签从后台切回前台时，该页 epoch +1。页内所有 `FyReveal`（`FyIn`/`FyPower`/`FyCome`/`FyDrive`）与 `FySettle` 在 `didChangeDependencies` 看到新 epoch 后只执行 `forward(from: 0)` —— **重播动画，不重建子树**；输入、滚动位置、课表选中星期与图片都保持原样。
  - 非激活页用 `TickerMode(enabled: false)` 暂停动画，后台不空转；减少动效设置下仍然直接显示终态。
- **今日页恢复分层编排**：`FyPower` 看板通电（520ms）→ 数字区分块 `FyIn` + `FySettle` 大数字落定（600ms，乱码逐位锁定）→ 下节课与快捷开始分块滑入 → 今日课程 `FyCome` 逐行亮起（320ms，38ms 错开）→ 离线小助手。切回今日时整套重播。
- **课表逐行入场回归**：行 key 为「星期 + 课程 id」的 `FyCome`，切换星期时课程卡逐行亮起（38ms 错开）；空课日也有 `FyCome`；切回课表或激活标签时重播。
- **标签切换快门升级**：`ClipPath` 快门带 **18px 斜边门**（随门落下逐渐拉直），门沿有 **3px 强调红线** 随门移动并淡出；底部 `FySlidingSelector` 红块继续 280ms mech 滑动，标签文字颜色/字重在 280ms 内同步过渡（`TweenAnimationBuilder`，首帧不滑入）。
- **确认滑块与数字确实在动**：测试在点击后 100ms 读取 `Transform` 偏移严格介于起点和终点（并非瞬移到终点），280ms 后到位；另一项测试在 epoch 激活后的重播中检查 `FyIn` 的 Opacity < 1、`FySettle` 回到乱码数字、`_StateProbe` 仍是同一个 State 对象且计数不变。
- 验证：`flutter analyze` 零问题；**40 项通过 + 3 项真实环境联调跳过**（`fy_ui_test.dart` 5 项）；重新渲染今日落定、快门中途、课表落定、今日重播中途 4 个 golden 帧检查（有动效、无溢出、无空白卡死）。v1.3.2 APK：`106,001,172` 字节，SHA-256 `2243dfc42cfe8cbbdc6c8ab85ff8372c6caacff1783026732cbe5584f7952e15`。

## v1.3.1 动效稳定性：去掉“闪一下”

- **根因一：入场动画收尾时切了组件树**。`FyReveal` 原本在动画完成的一帧从 `ClipRect → Transform → Opacity` 直接换成裸 `child`；Flutter 会把这棵子树重新挂载，里面的图片、输入框、`FySettle`、按钮状态都重新初始化一次，所以页面入场/消息气泡/待发图片刚播完时会“闪”一下。现在整段动画始终保留同一层结构，到位只把偏移归零、clipper 置空，**子树 State 不再被重建**（新增回归测试验证 State 对象与计数在播完后仍是同一个）。
- **根因二：底部标签切换时页面被整体重建**。原来的 `FyDrive(key: ValueKey('tab-$_index'))` 每次切页都会换掉整棵 `IndexedStack`，聊天草稿、滚动位置、课表选中星期都会丢，切回时闪回初始状态。改为稳定的 `_FyTabStage`：同一棵 `IndexedStack` 始终复用、控制器只裁切画面；切页仍是 360ms mech 擦入，但**不重建任何页面**（新增测试：切换到周二课程→切走→切回，周二仍保留）。
- **减少布局重排**：`FySlidingSelector` 从 `AnimatedPositioned(left/width)` 改为 `TweenAnimationBuilder` + `Transform.translate`（首帧不滑入）；`FyPressRow` 与可点 `FyCard` 的左缘色条 / 右移从 `AnimatedContainer(height)` / `AnimatedPadding` 改为 `Transform.scale` / `Transform.translate`；`FyButton` 擦入从 `widthFactor` 改为 `ClipRect` 裁切。动画过程只动裁切、位移、透明度和颜色，不再每帧触发布局。
- **颜色不再先闪出来**：`FyTabBar`、`FySegmented`、课表 7 日选择器与课程编辑星期选择的文字颜色/字重随滑块 280ms `ease` 同步过渡，不会在红块还没到之前就突然变白字。
- **去掉嵌套重复入场**：今日页 hero/统计/下一节课与课表课程卡不再在 `FyPageBody` 的 `FyIn` 内再套一层 `FyIn/FyPower/FyCome`；课表课程列表改为按选中日 key 的单个 `FyDrive` wipe，行/卡片带 `ValueKey` 保留身份，不产生双裁切或错位复用。
- **窄屏/大字号防溢出**：`FySection` 的眉标 + 中文标题改为可换行左组（`Expanded + Wrap`），右侧操作按钮固定在右，不再因为长英文眉标、系统大字号或替代字体把标题行挤到溢出。
- 验证：`flutter analyze` 零问题；**39 项通过 + 3 项真实环境联调跳过**（`fy_ui_test.dart` 4 项、`app_widget_test.dart` 4 项）；重新渲染今日（连续两次帧对比一致）、周二课表、专注、模型面板确认无溢出且 `FySettle` 不重播、模型面板截图与 v1.3.0 哈希一致。
- v1.3.1 APK：`106,001,172` 字节，SHA-256 `60da6134629e8b5ed130181ee19e1d953c1677112198494d6b0bc453474b31b9`。

## v1.3.0 新增：飞扬工业风界面 + Flutter 机械动效

- **视觉系统整体换代**（不再像默认 Material 风格）
  - 接入 `gkxqh/fy-ui` 的 Flutter 参考组件 `foc_app/lib/fy/`，适配本应用的 `material_ui` 与既有字体；深色纸面 `#0D0D0F` + 单一强调红 `#FF5340` + 语义状态色（成功绿/信息蓝/进行橙/注意黄/结构标注黄）。
  - 全屏根部铺 **40px 方格底纹**（只画一次）；移除圆角卡片、渐变、阴影和气泡尖角，改为 **1px 细线分区**、**对角双切角**（可点/重点：右上 + 左下 9px；大块面板：左上 22px）、**英文眉标 `// OVERVIEW` + 粗中文标题**、**等宽大数字**（`FyStat` 真实计数）。
  - 五页全部重排：今日看板（大数字 → 主操作 → 下一节课 → 课程列表 → 离线小助手）、专注（直角色计时框 + 24 格分段进度 + 分段时长选择）、课表（7 日滑动选择 + 日期与节次等宽排版）、聊天（切角用户气泡 / 左侧强调线助手气泡 / 直角输入区）、我的（工业风身份面板 + 设置行 + 更新/隐私面板）；模型面板、课表导入、课程编辑与更新面板同步改为 fy-ui 组件。
  - 底部导航换成 **FyTabBar**：当前标签为切角红块，底部有短墨线记号；切换时红块 280ms 滑到新标签。
- **Flutter 动效清单**（全部走 `Fy.d` / `Fy.reduceMotion`，系统「减少动态效果」时直接到终态）
  - 打开页面/列表：`FyIn` 分块擦入（160ms + 60ms 错开、上限 4 档）、`FyPower` 看板通电（垂直裁切展开 520ms）、`FyCome` 列表逐行亮起（320ms + 38ms 错开）。
  - 数字与反馈：`FySettle` 大数字落定（乱码 → 逐位锁定，600ms）；`FyButton` 按下墨色从左侧擦入（100ms / 松开 280ms）、处理中斜线纹，完成反馈可穿过一次（本应用用于确认/保存动作反馈）。
  - 行与选择：`FyPressRow` 左缘 3px 红色条由 0 长到整行并右移 6px；`FySlidingSelector` 用于专注时长、星期切换、课堂标签、在线/JSON 导入模式（280ms，mech 曲线）；`FySegmented` 当前段红块切角。
  - 进度与提示：`FyProgress` 24 格分段（已知进度按格点亮；未知进度 6 格一段 1600ms 扫过）；`FyNotice` 擦入提示条；`FyToast` 280ms 擦入 → 停留 2s → 160ms 擦掉；`FyHatch` 45° 斜线纹用于 `FySheet` 顶部把手。
  - 转场与弹层：底部面板 `showFySheet` 360ms 推入 / 240ms 退回（左上大切角）；确认/通用对话框 `showFyConfirm` / `showFyDialog` 280ms 从上往下「通电」裁切展开 / 180ms 关上；`FyDrive` 在底部标签页切换时做 360ms mech 快门擦入；消息列表新消息使用 `FyCome` 进场；待发图片预览用 `FyDrive` 擦入。
  - 无循环装饰动画、无弹簧/回弹/缩放弹出、无滚动视差/模糊；未知进度扫格只用于真实加载/下载状态。
- **代码与回归**
  - 新增 `lib/fy/`（从 `foc_app/lib/fy/` 移植，`FyColors`→`FyPalette`、`FyType`→`FyDesignType` 避免与既有调色板/字体工具冲突；`FyButton` 多控制器改用 `TickerProviderStateMixin` 适配当前 Flutter 的严格单 ticker 检查）。
  - 原有模型下载/多模态图片输入、课表导入、更新验签与安装器等**功能逻辑不变**；仅界面与交互反馈升级。`flutter analyze` 零问题；**37 项通过 + 3 项真实环境联调跳过**（新增 `fy_ui_test.dart` 3 项）。
  - v1.3.0 APK：`106,001,172` 字节，SHA-256 `b1bdc1a869166946c0685ba04df4df43a1c1a998b24a264c43960cd7124661f9`；截图见上方，测试边界同下（未在 Android 真机/模拟器实测动画手感）。

## 多模态档位：Gemma 4 E2B（v1.2.0 引入）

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
- 转换：每个「星期 + 节次 + 地点 + 老师」的上课安排转成一条可编辑课表条目，同名课程共用颜色；**保留每条安排的教学周**（决定开课/结课时间），超出 1–12 节会明确报错。
- 课表页点顶部提示条设置「开学日期」后，按教学周（周日换周）与结课时间过滤当日课表：首页今日课程与下一节课只显示当天仍在上的课，结课后自动隐藏；手工/示例课程默认每周都上。旧版本导入的课程没有教学周，需重新导入一次。

### 5. 软件更新（与桌面版同地址）

- 默认服务器 `https://feiyangup.misakamikoto.com.cn`；`我的 → 软件更新` 可修改并持久化地址、恢复默认。
- Android 清单 `https://feiyangup.misakamikoto.com.cn/api/update/android/stable.json` 与桌面共用 Ed25519 密钥 `feiyang-local-v1`（公钥 `e43v4RfO/2xtdhXxGpdnhRxZ1TgckdZzt0SPsfdOXI8=`）；先验签再解析，拒绝被篡改/平台不匹配的清单。
- 应用内下载显示进度，核对 APK 大小与 SHA-256，已下载有效包复用；点「安装更新」拉起 Android 系统安装器，由用户确认覆盖安装（`REQUEST_INSTALL_PACKAGES`，不会静默安装）。
- 更新服务器 **FeiyangUpdateServer 1.0.1**：支持 `/api/update/android/stable.json`、`health.updateAndroid`、Android 清单校验，同时保留 Windows x64/arm64 与 DLC。详见 [docs/UPDATE_SERVER.md](docs/UPDATE_SERVER.md)。

### 6. 我的 / 隐私

- 自定义性格、本地模型管理、软件更新、数据与隐私说明、开源许可与致谢。
- 没有账号系统、广告 SDK 或遥测。

## 下载与安装

- **直接下载 APK（v1.3.9，问天气自动请求位置，101.5 MB）**：[FeiyangPet-Android-v1.3.9.apk](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/download/v1.3.9/FeiyangPet-Android-v1.3.9.apk)
- **SHA-256**：`d757a21e00f5768605b173895bb7504a0c6d77764c723c8b42cbcb83e2cd5a7a`
- 历史版本：[v1.3.8（天气直答/准确性）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.3.8)、[v1.3.7（搜索超长/模板交替修复）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.3.7)、[v1.3.6（HEIC 转换）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.3.6)、[v1.3.5（主界面联网搜索开关）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.3.5)、[v1.3.4（手机聊天联网搜索）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.3.4)、[v1.3.3（课表按结课时间）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.3.3)、[v1.3.2（动效回归）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.3.2)、[v1.3.1（动效稳定性）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.3.1)、[v1.3.0（fy-ui 界面与动效）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.3.0)、[v1.2.0（Gemma 4 E2B 多模态）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.2.0)、[v1.1.0（更新服务器与课表导入）](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.1.0)、[v1.0.0](https://github.com/Mrwaaaang/Feiyang_Pet_Android/releases/tag/v1.0.0)。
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
- 把清单/APK 写入共享盘时用 [tool/stage_android_release.ps1](tool/stage_android_release.ps1)：同目录临时文件 + 原子替换 + 回读 SHA-256/签名，避免新清单更短时旧尾部残留导致 `Invalid JSON primitive`（事故记录见 [docs/UPDATE_SERVER.md](docs/UPDATE_SERVER.md)）。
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
  fy/                           fy-ui Flutter 参考实现（移植适配）：FyPalette、FyDesignType、FyTheme、FyButton、FyPanel、FySlidingSelector、FyIn/FyPower/FyCome/FySettle、FySheet/FyConfirm、FyProgress、FyToast 等
  controllers/
    chat_controller.dart        双档位管理、断点下载与 SHA-256、mmproj 加载、图片预处理、流式多模态生成
    focus_controller.dart       番茄钟状态机、后台时间结算、统计持久化
    schedule_controller.dart    离线课表 CRUD、下一节课、教务 ScheduledCourse → Course 转换
web_search.dart             通用联网搜索（Bing/DDG/SearXNG/Tavily/Brave、触发判定、来源上下文/SSRF 防护）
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
test/                           44 项单元/Widget/在线服务 mock 测试 + 3 项可选真实环境联调
```

## 测试与验证

- `flutter analyze --no-pub`：**No issues found**
- `flutter test --no-pub`：**50 项通过 + 3 项真实环境联调按环境变量跳过**
  - 原有 26 项：`app_logic_test`（3）、`app_widget_test`（4，含软件更新面板 v1.3.2 与「切换底部标签保留课表选中星期」状态回归）、`schedule_import_test`（4）、`schedule_online_service_test`（7，Mock HTTP）、`schedule_import_widget_test`（2）、`update_controller_test`（7）。
  - `multimodal_test.dart`（6）：模型目录文件大小/SHA/URL 与两档字段；图片预处理（1400×900 → 1280 宽 JPEG、小图保持、拒绝无效/空图）；初始化与旧 `chat.modelPath` 迁移、E2B 需 mmproj 齐全；纯文字档拒绝图片、E2B 未加载提示；多文件 E2B 下载从 `.part` 的 `Range: bytes=1300-` 续传、双文件 SHA-256 通过、删除释放；下载内容哈希不符会清理文件并报错。
  - `multimodal_widget_test.dart`（2）：模型面板两端档位、下载前确认（3.17 GB / 8 GB+ / 断点续传说明）；多模态聊天图片消息气泡、待发送缩略图/移除、无文字仅图片发送。
  - `web_search_test.dart`（6，v1.3.4）：通用搜索触发策略/问句清理、提供方解析、Bing HTML/上下文/来源、DuckDuckGo/SearXNG/Tavily/Brave 适配、失败降级；
  - `schedule_end_time_test.dart`（4，v1.3.3）：教学周反序列化/复制/持久化；开学日期→教学周（周日换周）与结课日期换算；今日课程与下一节课按结课周过滤、开学日期持久化；教务导入保留每条安排的教学周并按结课周隐藏已结课课程。
  - `fy_ui_test.dart`（5）：`FyPalette` 深色语义色与 40px 方格 / 9px 切角 token；系统「减少动态效果」时 `FyIn` 直接透传终态；`FyButton` 擦入点击、`FySegmented` 的 `FySlidingSelector` 280ms 位移——**v1.3.2 增加 100ms 中间帧断言**，偏移严格递增而非瞬移；`FyIn/FyDrive` 到位后不重建子树、State 与计数保持；**v1.3.2 新增** `FyMotionScope` epoch 重播测试：动画中透明度 <1、`FySettle` 回到过渡数字、State 对象不变。
- **真实 Gemma 4 E2B 多模态联调（Windows 主机，设置 `FEIYANG_TEST_MULTIMODAL_ROOT`）通过**：用同一套 `ChatController` + llamadart/llama.cpp CPU 运行时加载真实 Q4_0 主模型 + Q8_0 mmproj（3.1 秒）；对一张包含红圆、蓝方、绿条与文字 “APPLE 42” 的测试图提问，**5 次流式增量刷新、13.2 秒、73 tokens**，中文回答正确识别「红色圆形、蓝色方形、绿色横条、APPLE 42」；追问形状回答「圆、方和条状」；清空后仅发图片也能回答。
- **真实 Gemma 3 1B 联调（Windows 主机，`FEIYANG_TEST_GGUF_PATH`）**：v1.2.0 回归通过——10 次流式增量、约 1.9 秒、58 tokens、多轮与停止/卸载正常。
- **真实更新服务器联调（`FEIYANG_LIVE_UPDATE_TEST=1`）**：用 `UpdateController` 访问 `https://feiyangup.misakamikoto.com.cn`，v1.3.2/6 清单（106,001,172 字节、6 条说明、2281 bytes）Ed25519 验签通过 → 完整下载 APK（**405 次进度更新**，约 39 秒）→ 核对大小/SHA-256 → 安装器桩收到文件路径；公网 `health.updateAndroid = 1.3.2/6`，Windows `update = 0.5.4/9` 保持不变。清单与 APK 由 `tool/stage_android_release.ps1` 原子发布并回读校验。
- **APK 校验**：`aapt2 dump badging` 确认 `com.mrwaaaang.feiyang_pet_android` **v1.3.2（versionCode 6）**，权限仅 `INTERNET` + `REQUEST_INSTALL_PACKAGES`（及 Android 自动生成的动态接收器权限）；`native-code` 仅 `arm64-v8a` / `x86_64`，含两套 ggml/llama/llamadart 原生库与 `scu_ocr_lite` OCR 模型；`apksigner verify` 通过（debug keystore）；APK 106,001,172 bytes、SHA-256 `2243dfc42cfe8cbbdc6c8ab85ff8372c6caacff1783026732cbe5584f7952e15`。
- **界面验证**：v1.3.0 时 Flutter golden 在 390×844 逐张检查 11 张页面；v1.3.1 确认结构优化未改变外观；v1.3.2 新增 60fps 步进渲染检查：今日落定、标签切换 128ms 快门中途（斜边 + 移动红线 + 红块滑块）、课表落定、切回今日 240ms 重播中途（FyPower/FyIn 正在展开、内容未空白卡死），无溢出异常（`tester.takeException()` 为空）。动效由 widget 测试与 golden 检查动画中/终态，真机动画帧率与手感未测。
- **公网模型文件**：主模型 `Content-Range: bytes 0-15/2841481184`、mmproj `bytes 0-15/557368096`，均为 HTTP 206/`GGUF` 魔数，Range 可用于断点下载。
- **验证边界**：构建机没有管理员权限启用 Android 模拟器加速，TCG 软件模式无法启动，因此未在 Android 真机/模拟器实际安装或运行 v1.3.2；界面用 Flutter golden 与 widget 测试渲染检查。E2B 的加载/生成耗时是在 Windows 主机 CPU 上测得（v1.2.0 时 3.1 秒加载、13.2 秒/73 tokens），**手机的推理速度与内存压力尚未实测**，中低端手机不建议选择 E2B。在线教务只有移植的 Mock HTTP 测试，未用真实川大账号端到端登录。Gemma 4 原生支持音频/视频，但本应用目前只接入图片输入，不提供音频/视频上传 UI。

## 隐私

- 聊天推理在本机进行；模型、对话和图片都不上传到任何服务器。
- 专注记录、课表、性格提示词、更新服务器地址、所选模型档位保存在本机 `SharedPreferences`；模型保存在应用私有支持目录，更新 APK 保存在应用文档目录 `updates/`。
- 只有主动下载模型时访问更新服务器模型路径；只有主动检查/下载更新时访问更新服务器清单；只有主动使用在线教务导入时访问 `id.scu.edu.cn` 与 `zhjw.scu.edu.cn`。教务密码不保存在 Android 版中。
- 选图通过系统文件选择器进行，不申请媒体读取权限；图片先在本地缩放再送入本地模型。无遥测、无广告、无账号。

## 许可与致谢

- 本项目：**AGPL-3.0**（见 [LICENSE](LICENSE)）。
- [llamadart](https://github.com/leehack/llamadart) / [llama.cpp](https://github.com/ggml-org/llama.cpp)：MIT License。
- [gkxqh/fy-ui](https://github.com/gkxqh/fy-ui) 与 [gkxqh/foc_app](https://github.com/gkxqh/foc_app)（`lib/fy/`）：飞扬工业风设计语言与 Flutter 参考组件；按用户指定移植并适配（仓库声明为飞扬俱乐部自用、未附开源许可证）。
- 推荐模型：**Gemma 3 1B**、**Gemma 4 E2B**（Google，Gemma Terms of Use）；模型权重不随源码/APK 分发。
- 飞扬娘角色形象初稿：**MisakaMikotoOmO**（[misakamikoto.com.cn](http://misakamikoto.com.cn/)）；角色资产来自飞扬娘桌面项目，AGPL-3.0。
- 字体：Chakra Petch、IBM Plex Mono（SIL Open Font License 1.1）。
- 新依赖：`image`（MIT，纯 Dart 图片缩放）；`cryptography` / `dart_sm` / `scu_ocr_lite`（Apache-2.0）；`crypto`（BSD-3-Clause）；`open_filex`（BSD-3-Clause）。
- 更多第三方说明见 [THIRD-PARTY.md](THIRD-PARTY.md)。
