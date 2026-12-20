import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:feiyang_pet_android/controllers/update_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ChunkedPackageClient extends http.BaseClient {
  _ChunkedPackageClient(this._inner, this.bytes, this.onPackageRequest);

  final http.Client _inner;
  final List<int> bytes;
  final void Function() onPackageRequest;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path.endsWith('.apk')) {
      onPackageRequest();
      const chunkSize = 16 * 1024;
      final chunks = <List<int>>[];
      for (var offset = 0; offset < bytes.length; offset += chunkSize) {
        final end = offset + chunkSize < bytes.length
            ? offset + chunkSize
            : bytes.length;
        chunks.add(bytes.sublist(offset, end));
      }
      return http.StreamedResponse(
        Stream<List<int>>.fromIterable(chunks),
        200,
        contentLength: bytes.length,
        request: request,
      );
    }
    return _inner.send(request);
  }
}

class _Signer {
  _Signer(this._keyPair);

  final SimpleKeyPair _keyPair;
  static const keyId = 'test-update-key';

  static Future<_Signer> create() async =>
      _Signer(await Ed25519().newKeyPair());

  Future<UpdateEnvelopeVerifier> verifier() async {
    final publicKey = await _keyPair.extractPublicKey();
    return UpdateEnvelopeVerifier(
      publicKeys: {keyId: base64Encode(publicKey.bytes)},
    );
  }

  Future<String> envelope(Map<String, dynamic> payload) async {
    final raw = utf8.encode(jsonEncode(payload));
    final signature = await Ed25519().sign(raw, keyPair: _keyPair);
    return jsonEncode({
      'schema': 1,
      'keyId': keyId,
      'payload': base64Encode(raw),
      'signature': base64Encode(signature.bytes),
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Signer signer;
  late UpdateEnvelopeVerifier verifier;
  late Directory downloadsRoot;
  final apkBytes = List<int>.generate(300 * 1024, (index) => index % 251);
  final apkSha = crypto.sha256.convert(apkBytes).toString();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    signer = await _Signer.create();
    verifier = await signer.verifier();
    downloadsRoot = Directory.systemTemp.createTempSync('fy_update_test_');
    addTearDown(() {
      if (downloadsRoot.existsSync()) downloadsRoot.deleteSync(recursive: true);
    });
  });

  Map<String, dynamic> payload({
    int build = 2,
    String version = '1.1.0',
    String? sha256,
    int? size,
    String platform = 'android',
    String url = '/files/update/android/FeiyangPet-Android-v1.1.0.apk',
  }) => {
    'schema': 1,
    'channel': 'stable',
    'platform': platform,
    'version': version,
    'build': build,
    'minSupportedBuild': 1,
    'publishedAt': '2026-12-21T02:00:00+0800',
    'notes': ['同一地址更新服务器', '新增教务课表导入', '修复测试'],
    'package': {
      'url': url,
      'sha256': sha256 ?? apkSha,
      'size': size ?? apkBytes.length,
    },
  };

  Future<UpdateController> makeController(
    http.Client client, {
    int currentBuild = 1,
    Future<String?> Function(String path)? installer,
  }) async {
    final controller = UpdateController(
      client: client,
      verifier: verifier,
      currentVersion: '1.0.0',
      currentBuild: currentBuild,
      downloadsDirectory: () async => downloadsRoot,
      installer: installer ?? (_) async => null,
    );
    await controller.init();
    addTearDown(controller.dispose);
    return controller;
  }

  MockClient manifestClient(
    Future<String> Function(Map<String, dynamic> payload) envelope, {
    Map<String, dynamic>? overridePayload,
    List<int>? packageBytes,
    int packageStatus = 200,
  }) {
    return MockClient((request) async {
      if (request.url.path == '/api/update/android/stable.json') {
        return http.Response(
          await envelope(overridePayload ?? payload()),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path ==
          '/files/update/android/FeiyangPet-Android-v1.1.0.apk') {
        if (packageStatus != 200) return http.Response('boom', packageStatus);
        return http.Response.bytes(
          packageBytes ?? apkBytes,
          200,
          headers: {'content-type': 'application/vnd.android.package-archive'},
        );
      }
      return http.Response('not found', 404);
    });
  }

  test('默认与桌面版同地址；规范化地址、保存、恢复默认', () async {
    final controller = await makeController(
      MockClient((_) async {
        return http.Response('unused', 500);
      }),
    );
    expect(controller.serverUrl, kDefaultUpdateServer);
    expect(
      controller.manifestUrl,
      '$kDefaultUpdateServer/api/update/android/stable.json',
    );

    await controller.setServerUrl(
      'updates.example.test/api/update/android/stable.json',
    );
    expect(controller.serverUrl, 'https://updates.example.test');
    expect(controller.phase, UpdatePhase.idle);

    final restored = UpdateController(verifier: verifier);
    addTearDown(restored.dispose);
    await restored.init();
    expect(restored.serverUrl, 'https://updates.example.test');

    await controller.resetServerUrl();
    expect(controller.serverUrl, kDefaultUpdateServer);
    expect(
      () => controller.setServerUrl('ftp://example.test'),
      throwsA(isA<UpdateException>()),
    );
    expect(
      () => controller.setServerUrl('   '),
      throwsA(isA<UpdateException>()),
    );
  });

  test('检查更新：验签清单、解析字段、发现新版本并下载校验安装', () async {
    var manifestRequests = 0;
    var packageRequests = 0;
    final baseClient = MockClient((request) async {
      if (request.url.path == '/api/update/android/stable.json') {
        manifestRequests++;
        return http.Response(await signer.envelope(payload()), 200);
      }
      return http.Response('not found', 404);
    });
    final client = _ChunkedPackageClient(
      baseClient,
      apkBytes,
      () => packageRequests++,
    );
    String? installedPath;
    final controller = await makeController(
      client,
      installer: (path) async {
        installedPath = path;
        return null;
      },
    );
    await controller.setServerUrl('https://updates.example.test/');

    final progressSeen = <double>[];
    controller.addListener(() {
      final value = controller.progress;
      if (value != null) progressSeen.add(value);
    });

    expect(await controller.checkForUpdate(), isTrue);
    expect(manifestRequests, 1);
    expect(controller.phase, UpdatePhase.available);
    expect(controller.updateAvailable, isTrue);
    expect(controller.error, isNull);
    final manifest = controller.latest!;
    expect(manifest.version, '1.1.0');
    expect(manifest.build, 2);
    expect(manifest.notes, hasLength(3));
    expect(
      manifest.packageUrl,
      'https://updates.example.test/files/update/android/FeiyangPet-Android-v1.1.0.apk',
    );
    expect(manifest.packageSize, apkBytes.length);
    expect(manifest.packageSha256, apkSha);

    await controller.downloadUpdate();
    expect(packageRequests, 1);
    expect(controller.phase, UpdatePhase.readyToInstall);
    expect(controller.progress, 1);
    expect(controller.error, isNull);
    expect(progressSeen.any((value) => value > 0 && value < 1), isTrue);
    final path = controller.downloadedPath!;
    expect(path, contains('FeiyangPet-Android-v1.1.0.apk'));
    expect(File(path).readAsBytesSync(), apkBytes);
    expect(File('$path.part').existsSync(), isFalse);
    expect(controller.downloadedVersion, '1.1.0');
    expect(controller.downloadedBuild, 2);

    await controller.installDownloaded();
    expect(installedPath, path);
    expect(controller.error, isNull);
    expect(controller.notice, contains('系统安装器'));
    expect(controller.phase, UpdatePhase.readyToInstall);

    // 已下载且 SHA-256 正确的安装包可直接复用，不必再次下载。
    final second = await makeController(client);
    await second.setServerUrl('https://updates.example.test');
    await second.checkForUpdate();
    expect(second.phase, UpdatePhase.readyToInstall);
    expect(second.downloadedPath, path);
    expect(packageRequests, 1);
  });

  test('已是最新版本时不提示更新', () async {
    final controller = await makeController(
      manifestClient(signer.envelope, overridePayload: payload(build: 1)),
      currentBuild: 1,
    );
    expect(await controller.checkForUpdate(), isFalse);
    expect(controller.phase, UpdatePhase.upToDate);
    expect(controller.updateAvailable, isFalse);
    expect(controller.upToDate, isTrue);
    expect(controller.notice, contains('最新'));
    expect(controller.error, isNull);
  });

  test('签名被篡改的清单会被拒绝且不提示更新', () async {
    final client = MockClient((_) async {
      final valid = await signer.envelope(payload());
      final map = jsonDecode(valid) as Map<String, dynamic>;
      final signature = base64Decode(map['signature'] as String);
      signature[0] ^= 0xFF;
      map['signature'] = base64Encode(signature);
      return http.Response(jsonEncode(map), 200);
    });
    final controller = await makeController(client);
    expect(await controller.checkForUpdate(), isFalse);
    expect(controller.phase, UpdatePhase.error);
    expect(controller.error, contains('签名校验失败'));
    expect(controller.latest, isNull);
    expect(controller.updateAvailable, isFalse);
  });

  test('平台不匹配或服务器报错时不接受清单', () async {
    final wrongPlatform = await makeController(
      manifestClient(
        signer.envelope,
        overridePayload: payload(platform: 'windows-x64'),
      ),
    );
    await wrongPlatform.checkForUpdate();
    expect(wrongPlatform.phase, UpdatePhase.error);
    expect(wrongPlatform.error, contains('平台不匹配'));

    final badGateway = await makeController(
      MockClient((_) async => http.Response('busy', 503)),
    );
    await badGateway.checkForUpdate();
    expect(badGateway.phase, UpdatePhase.error);
    expect(badGateway.error, contains('HTTP 503'));
  });

  test('APK SHA-256 不符时删除下载文件并报错，不进入可安装状态', () async {
    final controller = await makeController(
      manifestClient(
        signer.envelope,
        overridePayload: payload(sha256: '0' * 64),
      ),
    );
    await controller.checkForUpdate();
    expect(controller.phase, UpdatePhase.available);
    await controller.downloadUpdate();
    expect(controller.phase, UpdatePhase.error);
    expect(controller.error, contains('SHA-256 校验失败'));
    expect(controller.downloadedPath, isNull);
    final dir = Directory('${downloadsRoot.path}/updates');
    if (dir.existsSync()) {
      expect(dir.listSync(), isEmpty);
    }
  });

  test('下载 HTTP 失败时给出错误且可重新检查', () async {
    final controller = await makeController(
      manifestClient(signer.envelope, packageStatus: 500),
    );
    await controller.checkForUpdate();
    expect(controller.phase, UpdatePhase.available);
    await controller.downloadUpdate();
    expect(controller.phase, UpdatePhase.error);
    expect(controller.error, contains('HTTP 500'));
    expect(controller.downloadedPath, isNull);
  });
}
