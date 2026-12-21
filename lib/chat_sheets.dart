import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'controllers/chat_controller.dart';
import 'fy/fy.dart';
import 'model_catalog.dart';
import 'models.dart';
import 'widgets.dart';

/// 编辑聊天自定义性格；保存后影响之后的每条请求。
Future<void> showPersonalityDialog(
  BuildContext context,
  ChatController chat,
) async {
  final controller = TextEditingController(text: chat.personality);
  final saved = await showFyDialog<bool>(
    context,
    builder: (dialogContext) => FyDialog(
      title: '自定义聊天性格',
      en: 'PERSONALITY',
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '写下你希望飞扬娘说话的语气、身份或习惯。它会作为前置提示词追加在内置系统提示之后，只保存在本机。',
              style: FyType.body(12.5, color: FyColors.gray, height: 1.55),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 5,
              minLines: 5,
              maxLength: 2000,
              autofocus: false,
              style: FyType.body(14.5, color: FyColors.ink, height: 1.55),
              decoration: const InputDecoration(
                hintText: '例如：像一位温柔但严格的学姐，回答分点、简洁。',
              ),
            ),
          ],
        ),
      ),
      actions: [
        FyButton(
          '恢复默认',
          kind: FyButtonKind.ghost,
          onPressed: () => controller.text = kDefaultChatPersonality,
        ),
        FyButton(
          '取消',
          kind: FyButtonKind.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        FyButton(
          '保存性格',
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    ),
  );
  if (saved == true) {
    await chat.setPersonality(controller.text);
  }
  controller.dispose();
}

/// 底部弹出模型管理：fy 底部面板（360ms 机械推入、左上大切角）。
Future<void> showModelSheet(BuildContext context, ChatController chat) {
  return showFySheet<void>(
    context,
    en: 'LOCAL MODELS',
    title: '本地聊天模型',
    children: [
      AnimatedBuilder(
        animation: chat,
        builder: (context, _) {
          final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
          return Padding(
            padding: EdgeInsets.only(bottom: 18 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FyMono(
                        '按手机性能选档位 / 推理与图片不出手机',
                        size: 10,
                        color: FyColors.dim,
                      ),
                    ),
                    FyIconAction(
                      icon: Icons.close_rounded,
                      tooltip: '关闭',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (chat.isModelLoaded) ...[
                  FyCard(
                    accentEdge: true,
                    borderColor:
                        (chat.supportsImages ? FyColors.info : FyColors.ok)
                            .withValues(alpha: 0.45),
                    padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          color: chat.supportsImages
                              ? FyColors.info
                              : FyColors.ok,
                          child: Icon(
                            chat.supportsImages
                                ? Icons.auto_awesome_rounded
                                : Icons.check_rounded,
                            color: FyColors.onAccent,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                chat.supportsImages
                                    ? '当前已加载 / 多模态（图片 + 文字）'
                                    : '当前已加载 / 纯文字',
                                style: FyType.body(
                                  12,
                                  color: chat.supportsImages
                                      ? FyColors.info
                                      : FyColors.ok,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${chat.displayModelName} / ${chat.modelFileName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FyType.mono(10, color: FyColors.ink2),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        FyButton(
                          '卸载',
                          kind: FyButtonKind.ghost,
                          onPressed: chat.generating || chat.busy
                              ? null
                              : () => chat.unloadModel(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (chat.error != null) ...[
                  FyNotice(chat.error!, tone: FyTone.danger),
                  const SizedBox(height: 10),
                ],
                if (chat.notice != null && chat.error == null) ...[
                  FyNotice(chat.notice!, tone: FyTone.ok),
                  const SizedBox(height: 10),
                ],
                const FyEyebrow('MODEL TIERS', slash: true),
                const SizedBox(height: 3),
                Text(
                  '模型档位 / 下载后完全离线运行',
                  style: FyType.mono(10, color: FyColors.dim),
                ),
                const SizedBox(height: 7),
                for (final spec in kModelCatalog) ...[
                  _ModelSpecCard(
                    chat: chat,
                    spec: spec,
                    onDownload: () => _downloadSpec(context, chat, spec),
                    onDelete: () => _deleteSpec(context, chat, spec),
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 2),
                FyButton(
                  '从手机选择本地 GGUF 文件',
                  kind: FyButtonKind.ghost,
                  icon: Icons.folder_open_rounded,
                  expand: true,
                  onPressed: chat.busy || chat.generating
                      ? null
                      : () => _pickLocalGguf(context, chat),
                ),
                const SizedBox(height: 9),
                Text(
                  '自定义 GGUF 默认按纯文字模型加载；需要看图请选 Gemma 4 E2B 多模态档位（主模型 + 视觉投影器 mmproj）。'
                  '模型只保存在应用私有目录，不会上传；断网下载已保留的进度会在下次点击时续传。',
                  style: FyType.body(11, color: FyColors.dim, height: 1.55),
                ),
              ],
            ),
          );
        },
      ),
    ],
  );
}

class _ModelSpecCard extends StatelessWidget {
  const _ModelSpecCard({
    required this.chat,
    required this.spec,
    required this.onDownload,
    required this.onDelete,
  });

  final ChatController chat;
  final LocalModelSpec spec;
  final VoidCallback onDownload;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final active = chat.activeModelId == spec.id;
    final loaded = active && chat.isModelLoaded;
    final ready = chat.isCatalogModelReady(spec.id);
    final downloading = chat.isModelDownloading(spec.id);
    final loading = active && chat.loadingModel;
    final accent = spec.multimodal ? FyColors.info : FyColors.accentWarm;
    final disabled = chat.busy || chat.generating;
    return FyCard(
      cut: spec.multimodal,
      accentEdge: loaded,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      borderColor: loaded
          ? accent.withValues(alpha: 0.65)
          : spec.multimodal
          ? accent.withValues(alpha: 0.35)
          : FyColors.rule,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  spec.name,
                  style: FyType.body(
                    16,
                    color: FyColors.ink,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              FyPill(
                label: spec.badge,
                color: accent,
                background: accent.withValues(alpha: 0.12),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            spec.description,
            style: FyType.body(12.5, color: FyColors.gray, height: 1.55),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                spec.multimodal
                    ? Icons.phone_iphone_rounded
                    : Icons.speed_rounded,
                size: 15,
                color: FyColors.dim,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  spec.requirements,
                  style: FyType.body(11.5, color: FyColors.ink2, height: 1.45),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FyMono(
            '${spec.capabilities} / ${spec.multimodal ? '2 个文件' : '1 个文件'} / ${spec.sizeLabel}',
            size: 9.5,
            color: FyColors.dim,
            maxLines: 2,
          ),
          const SizedBox(height: 10),
          if (downloading) ...[
            FyProgress(value: chat.downloadProgress),
            const SizedBox(height: 7),
            Text(
              '正在下载 ${chat.downloadProgress == null ? '' : '${((chat.downloadProgress ?? 0) * 100).toStringAsFixed(0)}% / '}'
              '${formatBytes(chat.downloadReceived)} / ${formatBytes(chat.downloadTotal > 0 ? chat.downloadTotal : spec.totalBytes)}',
              style: FyType.mono(10, color: FyColors.ink2),
            ),
            if (chat.downloadingFileName != null) ...[
              const SizedBox(height: 3),
              Text(
                chat.downloadingFileName!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FyType.mono(9, color: FyColors.dim),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              spec.multimodal
                  ? '大文件建议连接 Wi-Fi 并保持应用在前台；中断后再点下载会从断点继续，完成后自动校验 SHA-256 并加载。'
                  : '下载完成后会自动校验并加载。',
              style: FyType.body(10.5, color: FyColors.dim, height: 1.45),
            ),
          ] else if (loading) ...[
            const FyProgress(),
            const SizedBox(height: 7),
            Text(
              spec.multimodal
                  ? '正在加载主模型与视觉投影器，首次可能需要更久…'
                  : '正在加载模型到内存，首次可能需要十几秒…',
              style: FyType.body(12, color: FyColors.ink2),
            ),
          ] else ...[
            if (ready) ...[
              if (loaded)
                Row(
                  children: [
                    Icon(Icons.verified_rounded, size: 17, color: accent),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        '当前使用中 / ${spec.multimodal ? '可发图片' : '纯文字'}',
                        style: FyType.body(
                          12,
                          color: accent,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    FyButton(
                      '删除模型',
                      kind: FyButtonKind.danger,
                      onPressed: disabled ? null : onDelete,
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: FyButton(
                        '加载模型',
                        icon: Icons.play_arrow_rounded,
                        expand: true,
                        onPressed: disabled || loading
                            ? null
                            : () => chat.loadModelById(spec.id),
                      ),
                    ),
                    const SizedBox(width: 6),
                    FyButton(
                      '删除',
                      kind: FyButtonKind.ghost,
                      onPressed: disabled ? null : onDelete,
                    ),
                  ],
                ),
              if (loaded) ...[
                const SizedBox(height: 7),
                FyButton(
                  '重新加载',
                  kind: FyButtonKind.ghost,
                  icon: Icons.refresh_rounded,
                  expand: true,
                  onPressed: disabled
                      ? null
                      : () => chat.loadModelById(spec.id),
                ),
              ],
            ] else
              FyButton(
                spec.multimodal
                    ? '下载 ${spec.name.split(' · ').first}（${spec.sizeLabel}）'
                    : '下载 ${spec.name}（${spec.sizeLabel}）',
                icon: Icons.download_rounded,
                expand: true,
                onPressed: disabled ? null : onDownload,
              ),
            if (spec.multimodal) ...[
              const SizedBox(height: 8),
              Text(
                '文件：${spec.files.map((file) => file.fileName).join(' + ')}',
                style: FyType.mono(9, color: FyColors.dim, height: 1.45),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

Future<void> _downloadSpec(
  BuildContext context,
  ChatController chat,
  LocalModelSpec spec,
) async {
  if (!spec.multimodal) {
    await chat.downloadModel(spec.id);
    return;
  }
  final confirmed = await showFyConfirm(
    context,
    title: '下载 Gemma 4 E2B 多模态？',
    en: 'DOWNLOAD MULTIMODAL MODEL',
    body:
        '下载会占用约 ${spec.sizeLabel} 存储空间（主模型 ${formatBytes(spec.files.first.bytes)} + 视觉投影器 ${formatBytes(spec.files.last.bytes)}），建议连接 Wi-Fi。\n\n'
        '建议 8 GB+ 内存的 arm64 手机（12 GB 更从容）\n'
        '可用存储至少 4 GB，首次加载会久一些\n'
        '下载支持断点续传，完成后校验 SHA-256 并自动加载\n'
        '加载后可在聊天输入框左侧选图片，图片只在本机处理',
    confirmText: '下载（${spec.sizeLabel}）',
    cancelText: '取消',
  );
  if (confirmed) {
    await chat.downloadModel(spec.id);
  }
}

Future<void> _deleteSpec(
  BuildContext context,
  ChatController chat,
  LocalModelSpec spec,
) async {
  final confirmed = await showFyConfirm(
    context,
    title: '删除模型文件？',
    en: 'DELETE MODEL FILES',
    body:
        '将删除已下载的 ${spec.name}（约 ${spec.sizeLabel}）及未完成的下载文件，之后需要重新下载。课表和聊天设置不受影响。',
    confirmText: '删除',
    cancelText: '取消',
    danger: true,
  );
  if (confirmed) {
    await chat.deleteModelFiles(spec.id);
  }
}

Future<void> _pickLocalGguf(BuildContext context, ChatController chat) async {
  try {
    final result = await FilePicker.pickFile(type: FileType.any);
    final path = result?.path;
    if (path == null) return;
    if (!path.toLowerCase().endsWith('.gguf')) {
      if (context.mounted) {
        showFyToast(
          context,
          '请选择 .gguf 格式的模型文件',
          tone: FyTone.danger,
          bottomOffset: 96,
        );
      }
      return;
    }
    await chat.importModelFromPath(path);
  } catch (e) {
    if (context.mounted) {
      showFyToast(
        context,
        '无法打开文件选择器：$e',
        tone: FyTone.danger,
        bottomOffset: 96,
      );
    }
  }
}

/// 通用联网搜索设置：总开关、提供方、触发策略与可选实例/API Key（只保存在本机）。
Future<void> showWebSearchSheet(BuildContext context, ChatController chat) {
  var enabled = chat.webSearchEnabled;
  var provider = chat.webSearchProvider;
  var trigger = chat.webSearchTrigger;
  final searx = TextEditingController(text: chat.webSearchSearxngUrl);
  final tavily = TextEditingController(text: chat.webSearchTavilyKey);
  final brave = TextEditingController(text: chat.webSearchBraveKey);
  final city = TextEditingController(text: chat.webSearchDefaultCity);
  const providers = <(String, String)>[
    ('auto', '自动选择（按已配置的 Key/URL）'),
    ('bing', 'Bing（免密钥，默认）'),
    ('duckduckgo', 'DuckDuckGo（免密钥）'),
    ('searxng', 'SearXNG（自托管实例）'),
    ('tavily', 'Tavily（需要 API Key）'),
    ('brave', 'Brave Search（需要 API Key）'),
    ('off', '关闭'),
  ];
  const triggers = <(String, String)>[
    ('auto', '自动判断（事实/实时问题才搜索）'),
    ('always', '每条消息都先搜索'),
    ('command', '仅 /search 等显式命令'),
  ];
  return showFySheet<void>(
    context,
    en: 'WEB SEARCH',
    title: '联网搜索',
    children: [
      StatefulBuilder(
        builder: (context, setSheetState) {
          final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
          return SingleChildScrollView(
            padding: EdgeInsets.only(bottom: 16 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FyMono(
                  '与桌面聊天插件同一套通用搜索层：不绑定模型，不要求模型支持工具调用；搜索资料注入提示词，回答末尾附来源。',
                  size: 11,
                  color: FyColors.dim,
                  maxLines: 4,
                ),
                const SizedBox(height: 12),
                FyButton(
                  enabled ? '联网搜索：已开启（点此关闭）' : '联网搜索：已关闭（点此开启）',
                  kind: enabled ? FyButtonKind.ghost : FyButtonKind.primary,
                  icon: Icons.travel_explore_rounded,
                  expand: true,
                  onPressed: () => setSheetState(() => enabled = !enabled),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('web-search-provider-$provider'),
                  initialValue: provider,
                  isExpanded: true,
                  dropdownColor: FyColors.panel2,
                  style: FyType.body(14, color: FyColors.ink),
                  decoration: const InputDecoration(labelText: '搜索提供方'),
                  items: [
                    for (final item in providers)
                      DropdownMenuItem(value: item.$1, child: Text(item.$2)),
                  ],
                  onChanged: (value) {
                    if (value != null) setSheetState(() => provider = value);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: ValueKey('web-search-trigger-$trigger'),
                  initialValue: trigger,
                  isExpanded: true,
                  dropdownColor: FyColors.panel2,
                  style: FyType.body(14, color: FyColors.ink),
                  decoration: const InputDecoration(labelText: '何时联网'),
                  items: [
                    for (final item in triggers)
                      DropdownMenuItem(value: item.$1, child: Text(item.$2)),
                  ],
                  onChanged: (value) {
                    if (value != null) setSheetState(() => trigger = value);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: city,
                  style: FyType.body(14, color: FyColors.ink),
                  decoration: const InputDecoration(
                    labelText: '默认城市（天气查询用，可选）',
                    hintText: '例如：成都；不填则天气查询会先问城市',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: searx,
                  style: FyType.body(14, color: FyColors.ink),
                  decoration: const InputDecoration(
                    labelText: 'SearXNG 地址（可选）',
                    hintText: 'https://你的实例（需开启 JSON 输出）',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: tavily,
                  obscureText: true,
                  style: FyType.body(14, color: FyColors.ink),
                  decoration: const InputDecoration(labelText: 'Tavily API Key（可选）'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: brave,
                  obscureText: true,
                  style: FyType.body(14, color: FyColors.ink),
                  decoration: const InputDecoration(labelText: 'Brave API Key（可选）'),
                ),
                const SizedBox(height: 10),
                FyNotice(
                  '默认使用 Bing 免密钥通道（cn.bing.com）；密钥只保存在这台手机上。联网时只把查询词与抓取请求发给所选搜索服务/结果网站，对话历史与本地模型推理不上传；请勿搜索密码等敏感内容。搜索失败会降级为本地回答。',
                  tone: FyTone.info,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FyButton(
                        '取消',
                        kind: FyButtonKind.ghost,
                        expand: true,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FyButton(
                        '保存设置',
                        expand: true,
                        onPressed: () async {
                          await chat.setWebSearchEnabled(enabled);
                          await chat.updateWebSearchConfig(
                            provider: provider,
                            trigger: trigger,
                            searxngUrl: searx.text,
                            tavilyApiKey: tavily.text,
                            braveApiKey: brave.text,
                            defaultCity: city.text,
                          );
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    ],
  ).whenComplete(() {
    searx.dispose();
    tavily.dispose();
    brave.dispose();
    city.dispose();
  });
}
