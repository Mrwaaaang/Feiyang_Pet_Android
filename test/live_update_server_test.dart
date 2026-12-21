import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:feiyang_pet_android/controllers/update_controller.dart';

/// 可选的真实更新服务器联调（默认跳过）：
///   $env:FEIYANG_LIVE_UPDATE_TEST = "1"
///   flutter test --no-pub test/live_update_server_test.dart
///
/// 使用应用的 UpdateController 走真实 HTTPS：检查公网清单 → Ed25519 验签 →
/// 下载 101 MB APK → 大小/SHA-256 校验 → 进入 readyToInstall。
/// 不实际拉起安装器（installer 注入为桩）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final enabled = Platform.environment['FEIYANG_LIVE_UPDATE_TEST'] == '1';

  test(
    '真实更新服务器：桌面同地址、清单验签、APK 下载与 SHA-256 校验',
    () async {
      // Flutter 测试默认用 HttpOverrides 拦截网络并返回 400；这里是显式开启的
      // 真实服务器联调，恢复真实的 dart:io HttpClient。
      HttpOverrides.global = null;
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dir = Directory.systemTemp.createTempSync('fy_live_update_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      String? installedPath;
      final controller = UpdateController(
        currentVersion: '1.0.0',
        currentBuild: 1,
        downloadsDirectory: () async => dir,
        installer: (path) async {
          installedPath = path;
          return null;
        },
      );
      addTearDown(controller.dispose);
      await controller.init();
      expect(controller.serverUrl, kDefaultUpdateServer);

      final progress = <double>[];
      controller.addListener(() {
        final value = controller.progress;
        if (value != null) progress.add(value);
      });
      final available = await controller.checkForUpdate();
      expect(controller.error, isNull, reason: controller.error);
      expect(available, isTrue);
      expect(controller.phase, UpdatePhase.available);
      final manifest = controller.latest!;
      expect(manifest.version, '1.3.9');
      expect(manifest.build, 13);
      expect(manifest.packageSize, 106001172);
      expect(
        manifest.packageSha256,
        '2243dfc42cfe8cbbdc6c8ab85ff8372c6caacff1783026732cbe5584f7952e15',
      );
      expect(manifest.notes, isNotEmpty);
      // ignore: avoid_print
      print(
        '[live-update] 清单验签通过：v${manifest.version}/${manifest.build}，'
        '${manifest.packageSize} bytes，${manifest.notes.length} 条说明',
      );

      await controller.downloadUpdate();
      expect(controller.error, isNull, reason: controller.error);
      expect(controller.phase, UpdatePhase.readyToInstall);
      expect(controller.progress, 1);
      expect(progress.any((value) => value > 0 && value < 1), isTrue);
      final file = File(controller.downloadedPath!);
      expect(file.existsSync(), isTrue);
      expect(await file.length(), manifest.packageSize);
      expect(File('${file.path}.part').existsSync(), isFalse);
      // ignore: avoid_print
      print(
        '[live-update] APK 下载/校验通过：${file.path}，'
        '进度事件 ${progress.length} 次',
      );

      await controller.installDownloaded();
      expect(installedPath, file.path);
      expect(controller.error, isNull);
      // ignore: avoid_print
      print('[live-update] 安装器桩已收到文件：$installedPath');
    },
    skip: enabled ? false : '需要设置 FEIYANG_LIVE_UPDATE_TEST=1 访问真实更新服务器',
    timeout: const Timeout(Duration(minutes: 8)),
  );
}
