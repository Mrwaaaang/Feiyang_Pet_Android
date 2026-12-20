import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'controllers/chat_controller.dart';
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

/// 底部弹出模型管理：下载内置 Gemma 3 1B、导入本地 GGUF、加载/卸载。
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
          padding: EdgeInsets.fromLTRB(20, 2, 20, 18 + bottomInset),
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
                            'llama.cpp · CPU 离线推理 · 对话不出手机',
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
                const SizedBox(height: 16),
                if (chat.isModelLoaded) ...[
                  FyCard(
                    color: FyColors.okSoft,
                    borderColor: FyColors.ok.withValues(alpha: 0.35),
                    padding: const EdgeInsets.all(13),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          color: FyColors.ok,
                          size: 20,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '当前已加载',
                                style: FyType.body(
                                  12.5,
                                  color: FyColors.ok,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                chat.modelFileName,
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
                  const SizedBox(height: 12),
                ],
                FyCard(
                  padding: const EdgeInsets.all(15),
                  borderColor: FyColors.accent.withValues(alpha: 0.35),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            kMobileModelName,
                            style: FyType.body(
                              16,
                              color: FyColors.ink,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const FyPill(label: '推荐'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Google Gemma 3 1B 指令模型，中文对话自然，适合手机 CPU 离线推理。模型约 769 MB，首次下载后无需联网；建议手机可用内存 2 GB 以上。',
                        style: FyType.body(
                          12.5,
                          color: FyColors.gray,
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (chat.downloading || chat.importing) ...[
                        LinearProgressIndicator(
                          value: chat.downloadProgress,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          chat.importing
                              ? '正在导入本地模型… ${chat.downloadTotal > 0 ? '${formatBytes(chat.downloadReceived)} / ${formatBytes(chat.downloadTotal)}' : ''}'
                              : '正在下载模型… ${chat.downloadProgress == null ? formatBytes(chat.downloadReceived) : '${((chat.downloadProgress ?? 0) * 100).toStringAsFixed(0)}% · ${formatBytes(chat.downloadReceived)} / ${formatBytes(chat.downloadTotal > 0 ? chat.downloadTotal : kMobileModelBytes)}'}',
                          style: FyType.mono(10.5, color: FyColors.ink2),
                        ),
                      ] else if (chat.loadingModel) ...[
                        const Row(
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 9),
                            Text(
                              '正在加载模型到内存，首次可能需要十几秒…',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: FyColors.ink2,
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        if (chat.hasModelFile) ...[
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: chat.generating
                                  ? null
                                  : () =>
                                        chat.loadModelFromPath(chat.modelPath!),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: Text(
                                chat.isModelLoaded
                                    ? '重新加载已下载的模型'
                                    : '加载已下载的模型（${formatBytes(File(chat.modelPath!).lengthSync())}）',
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Center(
                            child: TextButton(
                              onPressed: chat.generating
                                  ? null
                                  : () => chat.downloadRecommendedModel(),
                              child: const Text('重新下载模型'),
                            ),
                          ),
                        ] else
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: chat.generating
                                  ? null
                                  : () => chat.downloadRecommendedModel(),
                              icon: const Icon(Icons.download_rounded),
                              label: const Text('下载并加载（769 MB）'),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                if (chat.error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    chat.error!,
                    style: FyType.body(
                      12.5,
                      color: FyColors.accentWarm,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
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
                const SizedBox(height: 10),
                Text(
                  '也可以把任意 .gguf 模型复制到手机后在这里选择导入。模型只保存在应用私有目录，不会上传；删除 App 数据会移除已下载的模型。',
                  style: FyType.body(11, color: FyColors.dim, height: 1.5),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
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
