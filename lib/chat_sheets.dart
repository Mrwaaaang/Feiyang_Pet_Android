import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'controllers/chat_controller.dart';
import 'model_catalog.dart';
import 'models.dart';
import 'widgets.dart';

/// 编辑聊天自定义性格；保存后影响之后的每条请求。
Future<void> showPersonalityDialog(
  BuildContext context,
  ChatController chat,
) async {
  final controller = TextEditingController(text: chat.personality);
  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.tune_rounded, color: FyColors.accentWarm, size: 21),
          SizedBox(width: 8),
          Text('自定义聊天性格'),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      actions: [
        TextButton(
          onPressed: () => controller.text = kDefaultChatPersonality,
          child: const Text('恢复默认'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('保存性格'),
        ),
      ],
    ),
  );
  if (saved == true) {
    await chat.setPersonality(controller.text);
  }
  controller.dispose();
}

/// 底部弹出模型管理：轻量 Gemma 3 1B（纯文字）与高性能手机用的
/// Gemma 4 E2B 多模态档位，支持分文件下载/断点续传/加载/卸载/删除与自定义 GGUF 导入。
Future<void> showModelSheet(BuildContext context, ChatController chat) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => AnimatedBuilder(
      animation: chat,
      builder: (context, _) {
        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(18, 2, 18, 18 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: FyColors.accentSoft,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.developer_board_rounded,
                        color: FyColors.accentWarm,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '本地聊天模型',
                            style: FyType.body(
                              18,
                              color: FyColors.ink,
                              weight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '按手机性能选档位 · 推理与图片不出手机',
                            style: FyType.mono(9.5, color: FyColors.dim),
                          ),
                        ],
                      ),
                    ),
                    FyIconAction(
                      icon: Icons.close_rounded,
                      tooltip: '关闭',
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (chat.isModelLoaded) ...[
                  FyCard(
                    color: FyColors.okSoft,
                    borderColor: FyColors.ok.withValues(alpha: 0.35),
                    padding: const EdgeInsets.all(13),
                    child: Row(
                      children: [
                        Icon(
                          chat.supportsImages
                              ? Icons.auto_awesome_rounded
                              : Icons.check_circle_rounded,
                          color: chat.supportsImages
                              ? FyColors.info
                              : FyColors.ok,
                          size: 20,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                chat.supportsImages
                                    ? '当前已加载 · 多模态（图片 + 文字）'
                                    : '当前已加载',
                                style: FyType.body(
                                  12.5,
                                  color: chat.supportsImages
                                      ? FyColors.info
                                      : FyColors.ok,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${chat.displayModelName} · ${chat.modelFileName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FyType.mono(10, color: FyColors.ink2),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: chat.generating || chat.busy
                              ? null
                              : () => chat.unloadModel(),
                          child: const Text('卸载'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (chat.error != null) ...[
                  _SheetNotice(text: chat.error!, danger: true),
                  const SizedBox(height: 10),
                ],
                if (chat.notice != null && chat.error == null) ...[
                  _SheetNotice(text: chat.notice!, danger: false),
                  const SizedBox(height: 10),
                ],
                Text(
                  '模型档位 · 下载后完全离线运行',
                  style: FyType.mono(
                    10,
                    color: FyColors.dim,
                    letterSpacing: 0.5,
                  ),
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
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: chat.busy || chat.generating
                        ? null
                        : () => _pickLocalGguf(context, chat),
                    icon: const Icon(Icons.folder_open_rounded),
                    label: const Text('从手机选择本地 GGUF 文件'),
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  '自定义 GGUF 默认按纯文字模型加载；需要看图请选 Gemma 4 E2B 多模态档位（主模型 + 视觉投影器 mmproj）。'
                  '模型只保存在应用私有目录，不会上传；断网下载已保留的进度会在下次点击时续传。',
                  style: FyType.body(11, color: FyColors.dim, height: 1.55),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _SheetNotice extends StatelessWidget {
  const _SheetNotice({required this.text, required this.danger});

  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: danger
            ? FyColors.accentSoft
            : FyColors.ok.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: danger
              ? FyColors.accent.withValues(alpha: 0.3)
              : FyColors.ok.withValues(alpha: 0.25),
        ),
      ),
      child: Text(
        text,
        style: FyType.body(
          11.5,
          color: danger ? FyColors.accentWarm : FyColors.ok,
          height: 1.5,
        ),
      ),
    );
  }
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
      padding: const EdgeInsets.all(14),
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
          const SizedBox(height: 7),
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
          const SizedBox(height: 3),
          Text(
            '${spec.capabilities} · ${spec.multimodal ? '2 个文件' : '1 个文件'}',
            style: FyType.mono(9.5, color: FyColors.dim),
          ),
          const SizedBox(height: 10),
          if (downloading) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: chat.downloadProgress,
                minHeight: 7,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              '正在下载 ${chat.downloadProgress == null ? '' : '${((chat.downloadProgress ?? 0) * 100).toStringAsFixed(0)}%'} · '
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
            Row(
              children: [
                const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    spec.multimodal
                        ? '正在加载主模型与视觉投影器，首次可能需要更久…'
                        : '正在加载模型到内存，首次可能需要十几秒…',
                    style: FyType.body(12, color: FyColors.ink2),
                  ),
                ),
              ],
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
                        '当前使用中 · ${spec.multimodal ? '可发图片' : '纯文字'}',
                        style: FyType.body(
                          12,
                          color: accent,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: disabled ? null : onDelete,
                      child: const Text('删除模型'),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: disabled || loading
                            ? null
                            : () => chat.loadModelById(spec.id),
                        icon: const Icon(Icons.play_arrow_rounded, size: 19),
                        label: Text('加载 ${spec.name}'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    TextButton(
                      onPressed: disabled ? null : onDelete,
                      child: const Text('删除'),
                    ),
                  ],
                ),
              if (loaded)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: disabled
                        ? null
                        : () => chat.loadModelById(spec.id),
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('重新加载'),
                  ),
                ),
            ] else
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: disabled ? null : onDownload,
                  icon: const Icon(Icons.download_rounded, size: 19),
                  label: Text(
                    spec.multimodal
                        ? '下载 ${spec.name.split(' · ').first}（${spec.sizeLabel}）'
                        : '下载 ${spec.name}（${spec.sizeLabel}）',
                  ),
                ),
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
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('下载 Gemma 4 E2B 多模态？'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '下载会占用约 ${spec.sizeLabel} 存储空间（主模型 ${formatBytes(spec.files.first.bytes)} + 视觉投影器 ${formatBytes(spec.files.last.bytes)}），建议连接 Wi-Fi。',
              style: FyType.body(13.5, color: FyColors.gray, height: 1.55),
            ),
            const SizedBox(height: 10),
            const Text(
              '• 建议 8 GB+ 内存的 arm64 手机（12 GB 更从容）\n'
              '• 可用存储至少 4 GB，首次加载会久一些\n'
              '• 下载支持断点续传，完成后校验 SHA-256 并自动加载\n'
              '• 加载后可在聊天输入框左侧选图片，图片只在本机处理',
              style: TextStyle(
                fontSize: 12.5,
                color: FyColors.ink2,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text('下载（${spec.sizeLabel}）'),
        ),
      ],
    ),
  );
  if (confirmed == true) {
    await chat.downloadModel(spec.id);
  }
}

Future<void> _deleteSpec(
  BuildContext context,
  ChatController chat,
  LocalModelSpec spec,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('删除模型文件？'),
      content: Text(
        '将删除已下载的 ${spec.name}（约 ${spec.sizeLabel}）及未完成的下载文件，之后需要重新下载。课表和聊天设置不受影响。',
        style: FyType.body(14, color: FyColors.gray, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('删除'),
        ),
      ],
    ),
  );
  if (confirmed == true) {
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
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('请选择 .gguf 格式的模型文件')));
      }
      return;
    }
    await chat.importModelFromPath(path);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('无法打开文件选择器：$e')));
    }
  }
}
