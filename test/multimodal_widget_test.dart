import 'dart:io';
import 'dart:typed_data';

import 'package:feiyang_pet_android/app_theme.dart';
import 'package:feiyang_pet_android/controllers/chat_controller.dart';
import 'package:feiyang_pet_android/model_catalog.dart';
import 'package:feiyang_pet_android/models.dart';
import 'package:feiyang_pet_android/pages/chat_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _WidgetPathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _WidgetPathProvider(this.root);
  final String root;

  @override
  Future<String?> getApplicationSupportPath() async => root;
}

Uint8List _tinyImage() {
  final image = img.Image(width: 64, height: 48);
  img.fill(image, color: img.ColorRgb8(240, 80, 60));
  return Uint8List.fromList(img.encodePng(image));
}

class _FakeMultimodalChat extends ChatController {
  _FakeMultimodalChat({required this.fakeMessages});

  final List<ChatMessage> fakeMessages;
  Uint8List? fakePending;
  final List<(String, Uint8List?)> sent = [];

  @override
  List<ChatMessage> get messages => fakeMessages;
  @override
  bool get isModelLoaded => true;
  @override
  bool get supportsImages => true;
  @override
  bool get canAttachImage => true;
  @override
  bool get canSend => true;
  @override
  bool get generating => false;
  @override
  bool get loadingModel => false;
  @override
  bool get busy => false;
  @override
  bool get attachingImage => false;
  @override
  String get activeModelId => kGemma4E2BModelId;
  @override
  String get displayModelName => 'Gemma 4 E2B · 多模态';
  @override
  String get modelFileName => 'gemma-4-E2B-it-Q4_0.gguf';
  @override
  String get personality => '默认性格';
  @override
  Uint8List? get pendingImageBytes => fakePending;
  @override
  String? get pendingImageName => fakePending == null ? null : 'red.png';
  @override
  void clearPendingImage() {
    fakePending = null;
    notifyListeners();
  }

  @override
  Future<void> sendMessage(String rawText) async {
    sent.add((rawText, fakePending));
    fakePending = null;
    notifyListeners();
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('模型面板展示轻量 1B 与 Gemma 4 E2B 多模态；下载前确认存储与内存要求', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final root = Directory.systemTemp.createTempSync('fy_mm_widget_');
    addTearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
    PathProviderPlatform.instance = _WidgetPathProvider(root.path);
    final chat = ChatController();
    await tester.runAsync(chat.init);
    addTearDown(chat.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFyTheme(),
        home: Scaffold(body: ChatPage(chat: chat)),
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('本地模型管理'));
    await tester.pumpAndSettle();
    expect(find.text('本地聊天模型'), findsOneWidget);
    expect(find.text('Gemma 3 1B'), findsOneWidget);
    expect(find.text('Gemma 4 E2B · 多模态'), findsOneWidget);
    expect(find.text('高性能手机 · 可看图'), findsOneWidget);
    expect(find.text('下载 Gemma 3 1B（769 MB）'), findsWidgets);
    final downloadE2b = find.text('下载 Gemma 4 E2B（3.17 GB）');
    expect(downloadE2b, findsOneWidget);
    expect(find.textContaining('建议 8 GB+ 内存'), findsWidgets);

    await tester.ensureVisible(downloadE2b);
    await tester.pumpAndSettle();
    await tester.tap(downloadE2b);
    await tester.pumpAndSettle();
    expect(find.text('下载 Gemma 4 E2B 多模态？'), findsOneWidget);
    expect(find.textContaining('3.17 GB'), findsWidgets);
    expect(find.textContaining('建议 8 GB+ 内存的 arm64 手机'), findsOneWidget);
    expect(find.textContaining('断点续传'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(chat.downloading, isFalse);
    expect(chat.isCatalogModelReady(kGemma4E2BModelId), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('多模态聊天：图片消息气泡、待发送缩略图、无文字也可发送', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final picture = _tinyImage();
    final chat = _FakeMultimodalChat(
      fakeMessages: [
        ChatMessage(
          id: 1,
          fromUser: true,
          text: '这张图片里是什么？',
          imageBytes: picture,
          imageName: 'red.png',
        ),
        const ChatMessage(
          id: 2,
          fromUser: false,
          text: '我看到一张以红色为主的图片。',
          meta: '0.5 秒 · 10 tokens',
        ),
      ],
    );
    addTearDown(chat.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFyTheme(),
        home: Scaffold(body: ChatPage(chat: chat)),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump();
    expect(find.text('本地多模态'), findsOneWidget);
    expect(find.text('这张图片里是什么？'), findsOneWidget);
    expect(find.text('我看到一张以红色为主的图片。'), findsOneWidget);
    expect(find.byTooltip('添加图片（本地多模态）'), findsOneWidget);
    expect(find.text('本地多模态 · 图片不上传'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 模拟已选好图片、尚未输入文字：预览出现，发送按钮可用，点击后把图片交给控制器。
    chat.fakePending = picture;
    chat.notifyListeners();
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    expect(find.textContaining('将随下一条消息发送给'), findsOneWidget);
    expect(find.byTooltip('移除图片'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();
    expect(chat.sent, hasLength(1));
    expect(chat.sent.single.$1, isEmpty);
    expect(chat.sent.single.$2, isNotNull);
    expect(tester.takeException(), isNull);
  });
}
