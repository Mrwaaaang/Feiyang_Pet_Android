import 'dart:async';
import 'dart:io';

import 'package:feiyang_pet_android/controllers/chat_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LivePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _LivePathProvider(this.root);
  final String root;

  @override
  Future<String?> getApplicationSupportPath() async => root;
}

/// 可选的真实模型测试（默认跳过）：
///   $env:FEIYANG_TEST_GGUF_PATH = "C:\path\to\gemma-3-1b.gguf"
///   flutter test --no-pub test/live_chat_controller_test.dart
///
/// 验证 ChatController 的真实 llamadart/llama.cpp 路径：加载、流式增量、
/// 多轮对话、手动停止与卸载。该测试在 Windows 主机运行同一套 Dart 逻辑与
/// llama.cpp CPU 运行时；Android 原生运行时由 llamadart build hook 另行打包。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final modelPath = Platform.environment['FEIYANG_TEST_GGUF_PATH'];

  test(
    '真实本地 GGUF：加载、流式逐字输出、多轮对话、手动停止与卸载',
    () async {
      final root = Directory.systemTemp.createTempSync('fy_live_chat_');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });
      PathProviderPlatform.instance = _LivePathProvider(root.path);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final chat = ChatController();
      addTearDown(chat.dispose);
      await chat.init();

      await chat.loadModelFromPath(modelPath!);
      expect(chat.loadingModel, isFalse);
      expect(chat.isModelLoaded, isTrue, reason: '模型加载失败：${chat.error}');
      expect(chat.error, isNull);

      final observedLengths = <int>[];
      chat.addListener(() {
        final messages = chat.messages;
        if (messages.isNotEmpty && !messages.last.fromUser) {
          observedLengths.add(messages.last.text.length);
        }
      });
      final watch = Stopwatch()..start();
      await chat.sendMessage('用三句简短的中文介绍你自己，不要输出思考过程。');
      watch.stop();
      expect(chat.generating, isFalse);
      expect(chat.error, isNull);
      expect(chat.messages.length, 2);
      expect(chat.messages.first.fromUser, isTrue);
      expect(chat.messages.last.fromUser, isFalse);
      expect(chat.messages.last.text.trim(), isNotEmpty);
      expect(chat.messages.last.meta, contains('秒'));
      expect(observedLengths, isNotEmpty, reason: '应至少收到一次流式增量');
      // ignore: avoid_print
      print(
        '[live] 首次流式：${observedLengths.length} 次刷新，'
        '用时 ${watch.elapsedMilliseconds} ms，meta=${chat.messages.last.meta}',
      );
      // ignore: avoid_print
      print('[live] 回答：${chat.messages.last.text.trim()}');

      // 第二轮：带上前文上下文继续对话。
      await chat.sendMessage('再用一句话总结你刚才说的。');
      expect(chat.error, isNull, reason: '${chat.error}');
      expect(chat.messages.length, 4);
      expect(chat.messages.last.text.trim(), isNotEmpty);
      // ignore: avoid_print
      print('[live] 第二轮回答：${chat.messages.last.text.trim()}');

      // 长回答生成中途手动停止：保留已显示文本并标「已停止」。
      final stopWatch = Stopwatch()..start();
      final future = chat.sendMessage(
        '请从一数到三百，只输出中文数字，用顿号分隔，不要解释。',
      );
      while (!chat.generating &&
          stopWatch.elapsed < const Duration(seconds: 5)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      var sawPartial = false;
      while (stopWatch.elapsed < const Duration(seconds: 90)) {
        final last = chat.messages.isEmpty ? null : chat.messages.last;
        if (last != null && !last.fromUser && last.text.trim().isNotEmpty) {
          sawPartial = true;
          break;
        }
        if (!chat.generating) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      if (sawPartial) {
        await chat.stopGenerating();
        await future.timeout(const Duration(seconds: 15));
        expect(chat.generating, isFalse);
        final last = chat.messages.last;
        expect(last.fromUser, isFalse);
        expect(last.streaming, isFalse);
        expect(last.meta, '已停止');
        // ignore: avoid_print
        print('[live] 手动停止成功，保留 ${last.text.length} 字符');
      } else {
        await future.timeout(const Duration(seconds: 30));
        // ignore: avoid_print
        print('[live] 回答在轮询前已自然完成，跳过停止断言');
      }

      await chat.unloadModel();
      expect(chat.isModelLoaded, isFalse);
      expect(chat.error, isNull);
    },
    skip: modelPath == null ? '需要设置 FEIYANG_TEST_GGUF_PATH 指向真实 GGUF 文件' : false,
    timeout: const Timeout(Duration(minutes: 6)),
  );
}
