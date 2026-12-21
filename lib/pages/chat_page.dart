import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../chat_sheets.dart';
import '../controllers/chat_controller.dart';
import '../fy/fy.dart';
import '../model_catalog.dart';
import '../models.dart';
import '../widgets.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.chat});

  final ChatController chat;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  static const _doubleEnterWindow = Duration(milliseconds: 500);
  final TextEditingController _input = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  final ScrollController _scroll = ScrollController();
  String _lastInputText = '';
  DateTime? _lastEnterAt;
  int? _lastEnterCursor;
  bool _suppressInputTracking = false;
  int _lastMessageSignature = -1;
  bool _autoScrollScheduled = false;

  ChatController get chat => widget.chat;

  @override
  void initState() {
    super.initState();
    _input.addListener(_onInputChanged);
    chat.addListener(_onChatChanged);
  }

  @override
  void dispose() {
    chat.removeListener(_onChatChanged);
    _input.removeListener(_onInputChanged);
    _input.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onChatChanged() {
    final signature = _messageSignature();
    if (signature != _lastMessageSignature) {
      _lastMessageSignature = signature;
      _scheduleAutoScroll();
    }
  }

  int _messageSignature() {
    var hash = chat.messages.length;
    for (final m in chat.messages) {
      hash = Object.hash(
        hash,
        m.id,
        m.text.length,
        m.streaming,
        m.meta,
        m.imageBytes?.length,
      );
    }
    return Object.hash(hash, chat.generating, chat.error);
  }

  void _scheduleAutoScroll() {
    if (_autoScrollScheduled) return;
    _autoScrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoScrollScheduled = false;
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  void _clearEnterTracking() {
    _lastEnterAt = null;
    _lastEnterCursor = null;
  }

  void _onInputChanged() {
    if (!mounted || _suppressInputTracking) return;
    final value = _input.value;
    final text = value.text;
    final selection = value.selection;
    final previous = _lastInputText;
    if (!selection.isValid || !selection.isCollapsed) {
      _clearEnterTracking();
      _lastInputText = text;
      setState(() {});
      return;
    }
    final cursor = selection.baseOffset;
    final insertedNewline =
        text.length == previous.length + 1 &&
        cursor > 0 &&
        cursor <= text.length &&
        text[cursor - 1] == '\n' &&
        text.substring(0, cursor - 1) + text.substring(cursor) == previous;
    if (!insertedNewline) {
      _clearEnterTracking();
      _lastInputText = text;
      setState(() {});
      return;
    }
    final now = DateTime.now();
    final lastAt = _lastEnterAt;
    final lastCursor = _lastEnterCursor;
    final isSecondEnter =
        lastAt != null &&
        lastCursor != null &&
        now.difference(lastAt) <= _doubleEnterWindow &&
        cursor - 1 == lastCursor;
    if (isSecondEnter) {
      final withoutNewlines =
          text.substring(0, cursor - 2) + text.substring(cursor);
      if (chat.canSend && withoutNewlines.trim().isNotEmpty) {
        _clearEnterTracking();
        _suppressInputTracking = true;
        _input.value = TextEditingValue(
          text: withoutNewlines,
          selection: TextSelection.collapsed(offset: cursor - 2),
        );
        _suppressInputTracking = false;
        _lastInputText = withoutNewlines;
        scheduleMicrotask(() {
          if (mounted) unawaited(_send());
        });
        setState(() {});
        return;
      }
    }
    _lastEnterAt = now;
    _lastEnterCursor = cursor;
    _lastInputText = text;
    setState(() {});
  }

  Future<void> _send() async {
    if (!chat.canSend) return;
    final text = _input.text;
    if (text.trim().isEmpty && chat.pendingImageBytes == null) return;
    _clearEnterTracking();
    _suppressInputTracking = true;
    _input.clear();
    _suppressInputTracking = false;
    _lastInputText = '';
    setState(() {});
    _inputFocus.requestFocus();
    await chat.sendMessage(text);
  }

  Future<void> _pickImage() async {
    if (!chat.canAttachImage) return;
    try {
      final result = await FilePicker.pickFile(type: FileType.image);
      final path = result?.path;
      if (path == null) return;
      await chat.attachImageFromPath(path);
    } catch (error) {
      if (!mounted) return;
      showFyToast(
        context,
        '无法打开图片选择器：$error',
        tone: FyTone.danger,
        bottomOffset: 96,
      );
    }
  }

  void _useSuggestion(String text) {
    if (!chat.isModelLoaded) {
      showModelSheet(context, chat);
      return;
    }
    _suppressInputTracking = true;
    _input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _suppressInputTracking = false;
    _lastInputText = text;
    unawaited(_send());
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: chat,
      builder: (context, _) {
        final top = MediaQuery.paddingOf(context).top;
        return Column(
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(16, top + 8, 8, 8),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: FyColors.rule)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const FyEyebrow('CHAT', slash: true),
                                const SizedBox(width: 8),
                                FyPill(
                                  label: chat.supportsImages
                                      ? '本地多模态'
                                      : chat.isModelLoaded
                                      ? '本地模型'
                                      : '离线',
                                  icon: chat.supportsImages
                                      ? Icons.auto_awesome_rounded
                                      : Icons.offline_bolt_outlined,
                                  color: chat.supportsImages
                                      ? FyColors.info
                                      : chat.isModelLoaded
                                      ? FyColors.ok
                                      : FyColors.accentWarm,
                                  background: chat.supportsImages
                                      ? FyColors.info.withValues(alpha: 0.14)
                                      : chat.isModelLoaded
                                      ? FyColors.okSoft
                                      : FyColors.accentSoft,
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '聊天',
                              style: FyType.display(
                                24,
                                color: FyColors.ink,
                                weight: FontWeight.w700,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FyIconAction(
                        icon: Icons.memory_rounded,
                        tooltip: '本地模型管理',
                        onPressed: chat.generating
                            ? null
                            : () => showModelSheet(context, chat),
                      ),
                      FyIconAction(
                        icon: Icons.tune_rounded,
                        tooltip: '自定义性格',
                        onPressed: chat.generating
                            ? null
                            : () => showPersonalityDialog(context, chat),
                      ),
                      FyIconAction(
                        icon: Icons.delete_sweep_outlined,
                        tooltip: '清空对话',
                        onPressed:
                            chat.messages.isEmpty ||
                                chat.generating ||
                                chat.busy
                            ? null
                            : () => chat.clearMessages(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(
                        Icons.travel_explore_rounded,
                        size: 12,
                        color: chat.webSearchEnabled
                            ? FyColors.ok
                            : FyColors.dim,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: FyMono(
                          chat.searching
                              ? '正在联网搜索…'
                              : (chat.searchNotice ??
                                    '联网搜索 / ${chat.webSearchEnabled ? chat.webSearchProvider : '关'}${chat.webSearchEnabled && chat.webSearchTrigger != 'auto' ? ' · ${chat.webSearchTrigger}' : ''}'),
                          size: 9.5,
                          color: chat.searchNotice != null &&
                                  !chat.searchNotice!.startsWith('已联网搜索')
                              ? FyColors.danger
                              : chat.webSearchEnabled
                              ? FyColors.ok
                              : FyColors.dim,
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        color: chat.isModelLoaded ? FyColors.ok : FyColors.dim,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          chat.supportsImages
                              ? '${chat.displayModelName} / 图片 + 文字 / 对话只在本机'
                              : chat.isModelLoaded
                              ? '${chat.modelFileName} / 对话只在本机'
                              : '轻量 1B 或 Gemma 4 E2B 多模态 / 下载后离线聊天',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FyType.mono(9.5, color: FyColors.dim),
                        ),
                      ),
                    ],
                  ),
                  if (chat.isModelLoaded) ...[
                    const SizedBox(height: 5),
                    FyMono(
                      '性格 / ${chat.personality}',
                      size: 10,
                      color: FyColors.gray,
                      maxLines: 1,
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: chat.messages.isEmpty && !chat.generating
                  ? _EmptyChat(
                      chat: chat,
                      onOpenModels: () => showModelSheet(context, chat),
                      onSuggestion: _useSuggestion,
                    )
                  : _MessageList(chat: chat, controller: _scroll),
            ),
            _Composer(
              chat: chat,
              controller: _input,
              focusNode: _inputFocus,
              onSend: _send,
              onPickImage: _pickImage,
              onStop: chat.stopGenerating,
              onDismissError: chat.clearNotice,
            ),
          ],
        );
      },
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({
    required this.chat,
    required this.onOpenModels,
    required this.onSuggestion,
  });

  final ChatController chat;
  final VoidCallback onOpenModels;
  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    final ready = chat.isModelLoaded;
    final description = ready
        ? chat.supportsImages
              ? '我是本地运行的 Gemma 4 E2B 多模态离线助手。点输入框左侧的图片按钮，可以发图问我是谁、读题、翻译图中文字；也可以直接聊天。图片和对话都不会离开手机。'
              : '我是本地运行的离线小助手。可以问我学习计划、代码、写作或随便聊聊；对话不会离开这台手机。\n想要看图？在右上角「本地模型管理」切换到 Gemma 4 E2B 多模态。'
        : chat.downloading
        ? '正在下载 ${chat.downloadingModelId == kGemma4E2BModelId ? 'Gemma 4 E2B 多模态' : '本地模型'} ${chat.downloadProgress == null ? '' : '${((chat.downloadProgress ?? 0) * 100).toStringAsFixed(0)}%'}，下载完成后就能离线聊天。'
        : chat.loadingModel
        ? chat.activeModelId == kGemma4E2BModelId
              ? '正在加载 Gemma 4 E2B 多模态模型与视觉投影器，首次可能需要更久…'
              : '正在把本地模型加载进内存，请稍候…'
        : '先选择本地模型：轻量 Gemma 3 1B（769 MB，纯文字）适合大多数手机；Gemma 4 E2B 多模态（3.17 GB，可看图）适合性能更好的手机。一次下载后断网可用，也可以导入已有 GGUF。';
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FyPower(
            child: FyCard(
              cut: true,
              accentEdge: true,
              padding: const EdgeInsets.fromLTRB(14, 12, 2, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FyEyebrow(
                            ready ? 'READY' : 'OFFLINE FIRST',
                            slash: true,
                            color: FyColors.accentInk,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            ready ? '想聊点什么？' : '把飞扬娘装进口袋',
                            style: FyType.body(
                              21,
                              color: FyColors.ink,
                              weight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            description,
                            style: FyType.body(
                              12.5,
                              color: FyColors.gray,
                              height: 1.65,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MascotImage(
                    ready
                        ? 'assets/images/mascot/smile_sm.webp'
                        : 'assets/images/mascot/wink_sm.webp',
                    height: 138,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!ready) ...[
            if (chat.downloading) ...[
              FyProgress(value: chat.downloadProgress),
              const SizedBox(height: 7),
              FyMono(
                '${formatBytes(chat.downloadReceived)} / ${formatBytes(chat.downloadTotal > 0 ? chat.downloadTotal : chat.downloadReceived)}',
                size: 10.5,
                color: FyColors.ink2,
              ),
              if (chat.downloadingFileName != null) ...[
                const SizedBox(height: 3),
                FyMono(
                  chat.downloadingFileName!,
                  size: 9.5,
                  color: FyColors.dim,
                  maxLines: 1,
                ),
              ],
              const SizedBox(height: 10),
            ] else if (chat.loadingModel) ...[
              const FyProgress(),
              const SizedBox(height: 7),
              const FyMono('正在加载模型…', size: 11, color: FyColors.ink2),
              const SizedBox(height: 10),
            ],
            FyIn(
              index: 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (chat.hasModelFile && !chat.loadingModel) ...[
                    FyButton(
                      '加载 ${chat.displayModelName}',
                      icon: Icons.play_arrow_rounded,
                      expand: true,
                      onPressed: () {
                        final path = chat.modelPath;
                        if (chat.activeModelId == kCustomModelId &&
                            path != null) {
                          chat.loadModelFromPath(path);
                        } else {
                          chat.loadModelById(chat.activeModelId);
                        }
                      },
                    ),
                    const SizedBox(height: 7),
                    FyButton(
                      '管理本地模型',
                      kind: FyButtonKind.ghost,
                      icon: Icons.developer_board_rounded,
                      expand: true,
                      onPressed: chat.busy ? null : onOpenModels,
                    ),
                  ] else ...[
                    FyButton(
                      '下载 Gemma 3 1B（769 MB）',
                      icon: Icons.download_rounded,
                      expand: true,
                      onPressed: chat.busy
                          ? null
                          : () => chat.downloadRecommendedModel(),
                    ),
                    const SizedBox(height: 7),
                    FyButton(
                      '高性能手机：Gemma 4 E2B 多模态',
                      kind: FyButtonKind.ghost,
                      icon: Icons.auto_awesome_rounded,
                      expand: true,
                      onPressed: chat.busy ? null : onOpenModels,
                    ),
                    const SizedBox(height: 7),
                    FyButton(
                      '导入 GGUF',
                      kind: FyButtonKind.ghost,
                      icon: Icons.folder_open_rounded,
                      expand: true,
                      onPressed: chat.busy ? null : onOpenModels,
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            const FyEyebrow('TRY ASKING', slash: true),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final suggestion in const [
                  '帮我规划今天的学习',
                  '用三句话解释什么是大语言模型',
                  '给我讲个冷笑话',
                  '写一段简短的加油话',
                ])
                  FyButton(
                    suggestion,
                    kind: FyButtonKind.ghost,
                    onPressed: () => onSuggestion(suggestion),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({required this.chat, required this.controller});

  final ChatController chat;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final messages = chat.messages;
    final showThinking =
        chat.generating &&
        (messages.isEmpty ||
            messages.last.fromUser ||
            messages.last.streaming == false);
    final showWorking =
        chat.generating &&
        messages.isNotEmpty &&
        !messages.last.fromUser &&
        messages.last.streaming &&
        messages.last.text.isEmpty;
    final count = messages.length + ((showThinking || showWorking) ? 1 : 0);
    return ListView.builder(
      controller: controller,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 12),
      itemCount: count,
      itemBuilder: (context, index) {
        if (index >= messages.length) {
          return FyCome(
            key: const ValueKey('thinking'),
            child: _ThinkingIndicator(
              text: showWorking ? '飞扬娘正在组织语言…' : '飞扬娘正在思考…',
            ),
          );
        }
        final message = messages[index];
        return FyCome(
          key: ValueKey('msg-${message.id}'),
          child: _MessageBubble(message: message),
        );
      },
    );
  }
}

class _ThinkingIndicator extends StatelessWidget {
  const _ThinkingIndicator({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            color: FyColors.panel2,
            child: const Icon(
              Icons.auto_awesome_rounded,
              size: 15,
              color: FyColors.accentWarm,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FyMono(text, size: 10, color: FyColors.gray),
                const SizedBox(height: 5),
                const FyProgress(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    if (message.fromUser) {
      const shape = FyCutBorder.click();
      return Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4, left: 44),
        child: Align(
          alignment: Alignment.centerRight,
          child: ClipPath(
            clipper: const ShapeBorderClipper(shape: shape),
            child: ColoredBox(
              color: FyColors.accent,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (message.imageBytes != null) ...[
                      Image.memory(
                        message.imageBytes!,
                        width: 218,
                        height: 176,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      message.text,
                      style: FyType.body(
                        14.5,
                        color: FyColors.onAccent,
                        weight: FontWeight.w600,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4, right: 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: FyColors.panel2,
              border: Border.all(color: FyColors.rule),
            ),
            alignment: Alignment.center,
            child: const MascotImage(
              'assets/images/mascot/stand_sm.webp',
              height: 29,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
                  decoration: const BoxDecoration(
                    color: FyColors.panel,
                    border: Border(
                      top: BorderSide(color: FyColors.rule),
                      right: BorderSide(color: FyColors.rule),
                      bottom: BorderSide(color: FyColors.rule),
                      left: BorderSide(color: FyColors.accent, width: 3),
                    ),
                  ),
                  child: Text(
                    message.streaming ? '${message.text}▍' : message.text,
                    style: FyType.body(14.5, color: FyColors.ink, height: 1.62),
                  ),
                ),
                if (message.meta != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 3, top: 5),
                    child: Text(
                      message.meta!,
                      style: FyType.mono(9.5, color: FyColors.dim),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.chat,
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.onPickImage,
    required this.onStop,
    required this.onDismissError,
  });

  final ChatController chat;
  final TextEditingController controller;
  final FocusNode focusNode;
  final Future<void> Function() onSend;
  final Future<void> Function() onPickImage;
  final Future<void> Function() onStop;
  final VoidCallback onDismissError;

  @override
  Widget build(BuildContext context) {
    final enabled = chat.isModelLoaded && !chat.loadingModel;
    final hasText = controller.text.trim().isNotEmpty;
    final hasImage = chat.pendingImageBytes != null;
    final canSend =
        enabled &&
        (hasText || hasImage) &&
        !chat.generating &&
        !chat.attachingImage;
    return Container(
      decoration: const BoxDecoration(
        color: FyColors.panel,
        border: Border(top: BorderSide(color: FyColors.rule)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (chat.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FyNotice(
                chat.error!,
                tone: FyTone.danger,
                actionLabel: '关闭',
                onTap: onDismissError,
              ),
            ),
          if (chat.attachingImage)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FyProgress(),
                  const SizedBox(height: 5),
                  Text(
                    '正在处理图片（缩放/压缩），请稍候…',
                    style: FyType.body(11.5, color: FyColors.gray),
                  ),
                ],
              ),
            )
          else if (chat.pendingImageBytes != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FyDrive(
                key: ValueKey(
                  'pending-${chat.pendingImageName}-${chat.pendingImageBytes!.length}',
                ),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(7, 7, 2, 7),
                  decoration: BoxDecoration(
                    color: FyColors.panel2,
                    border: Border.all(color: FyColors.rule),
                  ),
                  child: Row(
                    children: [
                      Image.memory(
                        chat.pendingImageBytes!,
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              chat.pendingImageName ?? '图片',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FyType.body(
                                12.5,
                                color: FyColors.ink2,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '将随下一条消息发送给 ${chat.displayModelName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FyType.body(10.5, color: FyColors.dim),
                            ),
                          ],
                        ),
                      ),
                      FyIconAction(
                        icon: Icons.close_rounded,
                        tooltip: '移除图片',
                        onPressed: chat.generating
                            ? null
                            : chat.clearPendingImage,
                      ),
                    ],
                  ),
                  ),
                ),
              ),
          // 联网搜索主界面直接开关：一点即开/关；高级提供方配置在右侧小按钮里。
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              children: [
                FySwitch(
                  value: chat.webSearchEnabled,
                  onChanged: (value) => unawaited(chat.setWebSearchEnabled(value)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    chat.webSearchEnabled
                        ? '联网搜索已开启 · ${chat.webSearchProvider == 'auto' ? '自动选择提供方' : chat.webSearchProvider}'
                        : '联网搜索已关闭 · 纯本地回答',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FyType.body(
                      11.5,
                      color: chat.webSearchEnabled
                          ? FyColors.ink2
                          : FyColors.dim,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                FyIconAction(
                  icon: Icons.tune_rounded,
                  tooltip: '搜索提供方设置',
                  onPressed: () => showWebSearchSheet(context, chat),
                ),
              ],
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (chat.supportsImages) ...[
                _RoundActionButton(
                  icon: chat.pendingImageBytes != null
                      ? Icons.photo_library_rounded
                      : Icons.add_photo_alternate_outlined,
                  tooltip: chat.pendingImageBytes != null
                      ? '更换图片'
                      : '添加图片（本地多模态）',
                  background: FyColors.panel2,
                  foreground: chat.canAttachImage
                      ? FyColors.info
                      : FyColors.dim,
                  onTap: chat.canAttachImage ? onPickImage : null,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  enabled: enabled,
                  minLines: 1,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  style: FyType.body(15, color: FyColors.ink, height: 1.5),
                  decoration: InputDecoration(
                    hintText: !enabled
                        ? (chat.loadingModel ? '模型加载中…' : '请先加载本地模型')
                        : chat.generating
                        ? '正在生成回答，可以先输入下一条…'
                        : chat.pendingImageBytes != null
                        ? '给这张图片问个问题…'
                        : '问飞扬娘一个问题…',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (chat.generating)
                _RoundActionButton(
                  icon: Icons.stop_rounded,
                  tooltip: '停止生成',
                  background: FyColors.panel2,
                  foreground: FyColors.accentWarm,
                  borderColor: FyColors.accent.withValues(alpha: 0.5),
                  onTap: onStop,
                )
              else
                _RoundActionButton(
                  icon: Icons.arrow_upward_rounded,
                  tooltip: '发送',
                  background: canSend ? FyColors.accent : FyColors.panel2,
                  foreground: canSend ? FyColors.onAccent : FyColors.dim,
                  onTap: canSend ? onSend : null,
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(3, 5, 2, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    enabled
                        ? (chat.generating
                              ? '正在逐字生成 · 可点右侧停止 · 先输入下一条不会丢'
                              : chat.supportsImages
                              ? 'Enter 换行 · 双击发送 · 左侧图片按钮看图'
                              : 'Enter 换行 · 快速连按两次 Enter 发送')
                        : '离线推理 · 模型与对话只保存在本机',
                    style: FyType.body(10.5, color: FyColors.dim),
                  ),
                ),
                if (chat.generating)
                  Text(
                    '本地 CPU 推理中',
                    style: FyType.mono(9, color: FyColors.accentWarm),
                  )
                else if (chat.supportsImages)
                  Text(
                    '本地多模态 · 图片不上传',
                    style: FyType.mono(9, color: FyColors.info),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundActionButton extends StatelessWidget {
  const _RoundActionButton({
    required this.icon,
    required this.tooltip,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.borderColor,
  });

  final IconData icon;
  final String tooltip;
  final Color background;
  final Color foreground;
  final Color? borderColor;
  final Future<void> Function()? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = FyCutBorder.click(
      side: BorderSide(color: borderColor ?? FyColors.rule),
    );
    return Tooltip(
      message: tooltip,
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: Material(
          color: background,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap == null ? null : () => onTap!(),
            splashFactory: NoSplash.splashFactory,
            highlightColor: FyColors.ink.withValues(alpha: 0.06),
            child: SizedBox(
              width: 46,
              height: 46,
              child: Icon(icon, size: 22, color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}
