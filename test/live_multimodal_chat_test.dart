import 'dart:io';
import 'dart:typed_data';

import 'package:feiyang_pet_android/controllers/chat_controller.dart';
import 'package:feiyang_pet_android/model_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MmPathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _MmPathProvider(this.root);
  final String root;

  @override
  Future<String?> getApplicationSupportPath() async => root;
}

Uint8List _buildTestPicture() {
  final canvas = img.Image(width: 1000, height: 680);
  img.fill(canvas, color: img.ColorRgb8(248, 246, 240));
  // 左上大红圆、右下蓝矩形、底部一条绿色横条——方便模型回答颜色/形状。
  img.fillCircle(
    canvas,
    x: 260,
    y: 250,
    radius: 160,
    color: img.ColorRgb8(220, 40, 35),
  );
  img.fillRect(
    canvas,
    x1: 610,
    y1: 170,
    x2: 900,
    y2: 430,
    color: img.ColorRgb8(35, 90, 215),
  );
  img.fillRect(
    canvas,
    x1: 220,
    y1: 520,
    x2: 780,
    y2: 570,
    color: img.ColorRgb8(45, 150, 70),
  );
  img.drawString(
    canvas,
    'APPLE 42',
    font: img.arial48,
    x: 360,
    y: 585,
    color: img.ColorRgb8(20, 20, 20),
  );
  return Uint8List.fromList(img.encodePng(canvas));
}

/// 可选的真实多模态联调（默认跳过）：
///   $env:FEIYANG_TEST_MULTIMODAL_ROOT = "C:\\...\\runtime-root"
///   runtime-root/models/ 下需要 gemma-4-E2B-it-Q4_0.gguf 与
///   mmproj-gemma-4-E2B-it-Q8_0.gguf（可为硬链接）。
///   flutter test --no-pub test/live_multimodal_chat_test.dart
///
/// 用同一套 ChatController + llamadart/llama.cpp CPU 运行时加载真实的
/// Gemma 4 E2B 多模态模型与视觉投影器：发一张带形状、颜色、英文与数字的图，
/// 验证流式中文回答、多轮追问，以及无文字仅图片发送。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final root = Platform.environment['FEIYANG_TEST_MULTIMODAL_ROOT'];

  test(
    '真实 Gemma 4 E2B 多模态：加载 mmproj、看图回答、多轮追问与仅图片发送',
    () async {
      PathProviderPlatform.instance = _MmPathProvider(root!);
      SharedPreferences.setMockInitialValues({
        'chat.modelId': kGemma4E2BModelId,
      });
      final chat = ChatController();
      addTearDown(chat.dispose);
      await chat.init();
      expect(chat.activeModelId, kGemma4E2BModelId);
      expect(chat.hasModelFile, isTrue);
      expect(chat.supportsImages, isFalse);

      final loadWatch = Stopwatch()..start();
      await chat.loadModelById(kGemma4E2BModelId);
      loadWatch.stop();
      expect(chat.error, isNull, reason: chat.error);
      expect(chat.isModelLoaded, isTrue);
      expect(chat.supportsImages, isTrue);
      expect(chat.mmprojPath, contains('mmproj-gemma-4-E2B-it-Q8_0.gguf'));
      expect(chat.mmprojPath, isNot(equals(chat.loadedModelPath)));
      // ignore: avoid_print
      print(
        '[live-mm] 加载成功 ${loadWatch.elapsedMilliseconds} ms：'
        '${chat.modelFileName} + ${chat.mmprojPath}',
      );

      final png = _buildTestPicture();
      await chat.attachImageBytes(png, name: 'shapes-apple-42.png');
      expect(chat.error, isNull, reason: chat.error);
      expect(chat.pendingImageBytes, isNotNull);
      expect(chat.pendingImageWidth, lessThanOrEqualTo(1280));
      expect(chat.pendingImageHeight, lessThanOrEqualTo(1280));
      // ignore: avoid_print
      print(
        '[live-mm] 图片预处理：${png.length} bytes → '
        '${chat.pendingImageBytes!.length} bytes '
        '(${chat.pendingImageWidth}x${chat.pendingImageHeight})',
      );

      final watch = Stopwatch()..start();
      final deltas = <int>[];
      chat.addListener(() {
        final messages = chat.messages;
        if (messages.isNotEmpty && !messages.last.fromUser) {
          deltas.add(messages.last.text.length);
        }
      });
      await chat.sendMessage('请用简体中文简要描述这张图片：有哪些颜色和形状？图里的英文单词和数字是什么？');
      watch.stop();
      expect(chat.error, isNull, reason: chat.error);
      expect(chat.messages, hasLength(2));
      expect(chat.messages.first.fromUser, isTrue);
      expect(chat.messages.first.imageBytes, isNotNull);
      expect(chat.messages.last.fromUser, isFalse);
      final firstReply = chat.messages.last.text.trim();
      expect(firstReply, isNotEmpty);
      expect(chat.pendingImageBytes, isNull);
      final lower = firstReply.toLowerCase();
      expect(
        lower.contains('apple') ||
            firstReply.contains('苹果') ||
            firstReply.contains('42') ||
            (firstReply.contains('红') && firstReply.contains('蓝')),
        isTrue,
        reason: '回答没有提到测试图里的特征：$firstReply',
      );
      expect(deltas.length, greaterThanOrEqualTo(2), reason: '应为流式逐字输出');
      // ignore: avoid_print
      print(
        '[live-mm] 看图首轮：${deltas.length} 次刷新，'
        '${watch.elapsedMilliseconds} ms，meta=${chat.messages.last.meta}',
      );
      // ignore: avoid_print
      print('[live-mm] 回答：$firstReply');

      // 追问：需要结合上一轮图片内容。
      await chat.sendMessage('刚才那张图片里有哪些形状？请用一句话回答，不要再描述文字。');
      expect(chat.error, isNull, reason: chat.error);
      expect(chat.messages, hasLength(4));
      expect(chat.messages.last.fromUser, isFalse);
      expect(chat.messages.last.text.trim(), isNotEmpty);
      // ignore: avoid_print
      print('[live-mm] 第二轮回答：${chat.messages.last.text.trim()}');

      // 无文字仅图片发送（清空后新会话）。
      chat.clearMessages();
      await chat.attachImageBytes(png, name: 'only-image.png');
      expect(chat.pendingImageBytes, isNotNull);
      await chat.sendMessage('');
      expect(chat.error, isNull, reason: chat.error);
      expect(chat.messages, hasLength(2));
      expect(chat.messages.first.imageBytes, isNotNull);
      expect(chat.messages.first.text, isNotEmpty);
      expect(chat.messages.last.text.trim(), isNotEmpty);
      // ignore: avoid_print
      print('[live-mm] 仅图片发送回答：${chat.messages.last.text.trim()}');

      await chat.unloadModel();
      expect(chat.isModelLoaded, isFalse);
      expect(chat.supportsImages, isFalse);
    },
    skip: root == null || root.isEmpty
        ? '需要设置 FEIYANG_TEST_MULTIMODAL_ROOT 指向含 models/ 的测试根目录'
        : false,
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
