import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:feiyang_pet_android/controllers/chat_controller.dart';
import 'package:feiyang_pet_android/image_utils.dart';
import 'package:feiyang_pet_android/model_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestPathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _TestPathProvider(this.root);
  final String root;

  @override
  Future<String?> getApplicationSupportPath() async => root;
}

class _RangeClient extends http.BaseClient {
  _RangeClient(this.files);
  final Map<String, List<int>> files;
  final List<String?> ranges = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final name = request.url.pathSegments.last;
    final data = files[name];
    if (data == null) {
      return http.StreamedResponse(
        Stream<List<int>>.value(<int>[]),
        404,
        request: request,
      );
    }
    final range = request.headers['Range'];
    ranges.add(range);
    if (range != null && range.startsWith('bytes=')) {
      final start = int.parse(range.substring(6).split('-').first);
      if (start >= data.length) {
        return http.StreamedResponse(
          Stream<List<int>>.value(<int>[]),
          416,
          request: request,
        );
      }
      return http.StreamedResponse(
        Stream<List<int>>.fromIterable([
          data.sublist(
            start,
            (start + 97 < data.length) ? start + 97 : data.length,
          ),
          if (start + 97 < data.length) data.sublist(start + 97),
        ]),
        206,
        contentLength: data.length - start,
        headers: {
          'content-range': 'bytes $start-${data.length - 1}/${data.length}',
        },
        request: request,
      );
    }
    return http.StreamedResponse(
      Stream<List<int>>.fromIterable([
        if (data.length > 100) data.sublist(0, 100),
        if (data.length > 100) data.sublist(100),
      ]),
      200,
      contentLength: data.length,
      request: request,
    );
  }
}

String _sha(List<int> bytes) => crypto.sha256.convert(bytes).toString();

Uint8List _samplePng() {
  final canvas = img.Image(width: 1400, height: 900);
  img.fill(canvas, color: img.ColorRgb8(250, 245, 235));
  img.fillCircle(
    canvas,
    x: 350,
    y: 450,
    radius: 220,
    color: img.ColorRgb8(220, 50, 45),
  );
  img.fillRect(
    canvas,
    x1: 850,
    y1: 250,
    x2: 1200,
    y2: 620,
    color: img.ColorRgb8(40, 90, 220),
  );
  return Uint8List.fromList(img.encodePng(canvas));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late LocalModelSpec g3;
  late LocalModelSpec e2b;
  final tiny3 = List<int>.generate(3100, (i) => (i * 7 + 13) % 251);
  final tinyMain = List<int>.generate(5200, (i) => (i * 11 + 3) % 251);
  final tinyMm = List<int>.generate(900, (i) => (i * 5 + 1) % 251);

  LocalModelSpec makeG3() => LocalModelSpec(
    id: kGemma3ModelId,
    name: '轻量测试 1B',
    badge: '轻量',
    description: 'test',
    requirements: 'test',
    capabilities: 'text',
    files: [
      ModelFileSpec(
        fileName: 'tiny-g3.gguf',
        bytes: tiny3.length,
        sha256: _sha(tiny3),
      ),
    ],
    contextSize: 512,
    recommended: true,
  );

  LocalModelSpec makeE2b({String? mainSha}) => LocalModelSpec(
    id: kGemma4E2BModelId,
    name: '轻量测试 E2B',
    badge: '多模态',
    description: 'test',
    requirements: 'test',
    capabilities: 'image',
    files: [
      ModelFileSpec(
        fileName: 'tiny-e2b.gguf',
        bytes: tinyMain.length,
        sha256: mainSha ?? _sha(tinyMain),
      ),
      ModelFileSpec(
        fileName: 'tiny-mmproj.gguf',
        bytes: tinyMm.length,
        sha256: _sha(tinyMm),
      ),
    ],
    contextSize: 1024,
    mmprojFile: true,
    multimodal: true,
  );

  setUp(() {
    root = Directory.systemTemp.createTempSync('fy_mm_test_');
    PathProviderPlatform.instance = _TestPathProvider(root.path);
    Directory('${root.path}/models').createSync(recursive: true);
    g3 = makeG3();
    e2b = makeE2b();
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('模型目录：轻量 1B 与高性能手机 Gemma 4 E2B 多模态档位', () {
    expect(kModelCatalog, hasLength(2));
    expect(kGemma3Spec.id, kGemma3ModelId);
    expect(kGemma3Spec.multimodal, isFalse);
    expect(kGemma3Spec.files, hasLength(1));
    expect(kGemma3Spec.primaryFile.bytes, 806058400);
    expect(
      kGemma3Spec.primaryFile.url,
      'https://feiyangup.misakamikoto.com.cn/models/mobile/gemma-3-1b-it-Q4_K_M.gguf',
    );

    expect(kGemma4E2BSpec.id, kGemma4E2BModelId);
    expect(kGemma4E2BSpec.multimodal, isTrue);
    expect(kGemma4E2BSpec.files, hasLength(2));
    expect(kGemma4E2BSpec.primaryFile.fileName, 'gemma-4-E2B-it-Q4_0.gguf');
    expect(kGemma4E2BSpec.primaryFile.bytes, 2841481184);
    expect(
      kGemma4E2BSpec.projectorFile!.fileName,
      'mmproj-gemma-4-E2B-it-Q8_0.gguf',
    );
    expect(kGemma4E2BSpec.projectorFile!.bytes, 557368096);
    expect(kGemma4E2BSpec.totalBytes, 3398849280);
    expect(kGemma4E2BSpec.contextSize, 4096);
    expect(kGemma4E2BSpec.sizeLabel, '3.17 GB');
    expect(modelSpecById(kGemma4E2BModelId), same(kGemma4E2BSpec));
    expect(
      modelSpecForFileName('gemma-4-E2B-it-Q4_0.gguf'),
      same(kGemma4E2BSpec),
    );
    expect(
      modelSpecForFileName('gemma-3-1b-it-Q4_K_M.gguf'),
      same(kGemma3Spec),
    );
    expect(modelSpecForFileName('other.gguf'), isNull);
    for (final spec in kModelCatalog) {
      for (final file in spec.files) {
        expect(file.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
        expect(file.url, contains('/models/mobile/${file.fileName}'));
      }
    }
  });

  test('图片预处理：大图缩小到 1280、转成 JPEG，小图保持尺寸', () async {
    final big = await prepareChatImage(_samplePng());
    expect(big.width, 1280);
    expect(big.height, greaterThan(700));
    expect(big.bytes.length, lessThan(500 * 1024));
    // JPEG 魔数。
    expect(big.bytes.sublist(0, 3), [0xFF, 0xD8, 0xFF]);
    final decoded = img.decodeJpg(big.bytes)!;
    expect(decoded.width, big.width);
    expect(decoded.height, big.height);

    final smallImage = img.Image(width: 120, height: 80);
    img.fill(smallImage, color: img.ColorRgb8(20, 120, 220));
    final small = await prepareChatImage(
      Uint8List.fromList(img.encodePng(smallImage)),
    );
    expect(small.width, 120);
    expect(small.height, 80);

    await expectLater(
      prepareChatImage(Uint8List.fromList(<int>[1, 2, 3, 4])),
      throwsA(isA<FormatException>()),
    );
    await expectLater(
      prepareChatImage(Uint8List(0)),
      throwsA(isA<FormatException>()),
    );
  });

  test('初始化与旧版模型偏好迁移：默认 1B，能恢复 E2B 选择', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final c = ChatController(catalog: [g3, e2b]);
    addTearDown(c.dispose);
    await c.init();
    expect(c.activeModelId, kGemma3ModelId);
    expect(c.hasModelFile, isFalse);
    expect(c.supportsImages, isFalse);

    // 旧版只有 chat.modelPath：自动识别为 Gemma 3 1B 档位。
    final g3File = File('${root.path}/models/tiny-g3.gguf')
      ..writeAsBytesSync(tiny3);
    SharedPreferences.setMockInitialValues({
      'chat.modelPath': g3File.path,
      'chat.personality': '测试性格',
    });
    final migrated = ChatController(catalog: [g3, e2b]);
    addTearDown(migrated.dispose);
    await migrated.init();
    expect(migrated.activeModelId, kGemma3ModelId);
    expect(migrated.hasModelFile, isTrue);
    expect(migrated.modelFileName, 'tiny-g3.gguf');
    expect(migrated.personality, '测试性格');

    // 保存了 E2B 选择：两个文件都齐才算已下载。
    File('${root.path}/models/tiny-e2b.gguf').writeAsBytesSync(tinyMain);
    SharedPreferences.setMockInitialValues({'chat.modelId': kGemma4E2BModelId});
    final partial = ChatController(catalog: [g3, e2b]);
    addTearDown(partial.dispose);
    await partial.init();
    expect(partial.activeModelId, kGemma4E2BModelId);
    expect(partial.hasModelFile, isFalse, reason: '缺少 mmproj 不应算已下载');
    File('${root.path}/models/tiny-mmproj.gguf').writeAsBytesSync(tinyMm);
    final ready = ChatController(catalog: [g3, e2b]);
    addTearDown(ready.dispose);
    await ready.init();
    expect(ready.hasModelFile, isTrue);
    expect(ready.displayModelName, '轻量测试 E2B');
    expect(ready.modelFileName, 'tiny-e2b.gguf');
    expect(ready.isCatalogModelReady(kGemma4E2BModelId), isTrue);
    expect(ready.supportsImages, isFalse, reason: '尚未加载引擎');
  });

  test('纯文字档位拒绝图片输入并说明切换方式；E2B 未加载时提示先加载', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final c = ChatController(catalog: [g3, e2b]);
    addTearDown(c.dispose);
    await c.init();
    await c.attachImageBytes(_samplePng(), name: 'red.png');
    expect(c.error, contains('当前模型只支持文字输入'));
    expect(c.pendingImageBytes, isNull);

    SharedPreferences.setMockInitialValues({'chat.modelId': kGemma4E2BModelId});
    final e = ChatController(catalog: [g3, e2b]);
    addTearDown(e.dispose);
    await e.init();
    await e.attachImageBytes(_samplePng(), name: 'red.png');
    expect(e.error, contains('加载 Gemma 4 E2B 多模态模型'));
    expect(e.pendingImageBytes, isNull);
  });

  test('多文件 E2B 下载：从 .part 的 Range 续传、双文件哈希校验、删除释放', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final files = <String, List<int>>{
      'tiny-e2b.gguf': tinyMain,
      'tiny-mmproj.gguf': tinyMm,
    };
    final client = _RangeClient(files);
    final c = ChatController(
      catalog: [g3, e2b],
      httpClientFactory: () => client,
    );
    addTearDown(c.dispose);
    await c.init();
    // 模拟上次下载中断：主模型已有前 1300 字节。
    File('${root.path}/models/tiny-e2b.gguf.part')
        .writeAsBytesSync(tinyMain.sublist(0, 1300));

    final progress = <double>[];
    c.addListener(() {
      final p = c.downloadProgress;
      if (p != null) progress.add(p);
    });
    await c.downloadModel(kGemma4E2BModelId);
    // 下载本身成功；测试用假 GGUF 无法被 llama.cpp 加载，这是预期路径。
    expect(c.error, contains('模型加载失败'));
    expect(client.ranges.contains('bytes=1300-'), isTrue);
    expect(client.ranges.contains('bytes=0-'), isFalse);
    expect(c.isCatalogModelReady(kGemma4E2BModelId), isTrue);
    expect(
      File('${root.path}/models/tiny-e2b.gguf').readAsBytesSync(),
      tinyMain,
    );
    expect(
      File('${root.path}/models/tiny-mmproj.gguf').readAsBytesSync(),
      tinyMm,
    );
    expect(
      File('${root.path}/models/tiny-e2b.gguf.part').existsSync(),
      isFalse,
    );
    expect(progress.any((p) => p > 0 && p < 1), isTrue);
    expect(c.downloading, isFalse);

    await c.deleteModelFiles(kGemma4E2BModelId);
    expect(c.isCatalogModelReady(kGemma4E2BModelId), isFalse);
    expect(File('${root.path}/models/tiny-e2b.gguf').existsSync(), isFalse);
    expect(File('${root.path}/models/tiny-mmproj.gguf').existsSync(), isFalse);
  });

  test('下载内容 SHA-256 不符时删除文件并报错', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final corrupted = List<int>.generate(
      tinyMain.length,
      (i) => (i * 3 + 5) % 251,
    );
    final client = _RangeClient({
      'tiny-e2b.gguf': corrupted,
      'tiny-mmproj.gguf': tinyMm,
    });
    final badSha = makeE2b(mainSha: _sha(tinyMain));
    final c = ChatController(
      catalog: [g3, badSha],
      httpClientFactory: () => client,
    );
    addTearDown(c.dispose);
    await c.init();
    await c.downloadModel(kGemma4E2BModelId);
    expect(c.error, contains('SHA-256 校验失败'));
    expect(c.downloading, isFalse);
    expect(File('${root.path}/models/tiny-e2b.gguf').existsSync(), isFalse);
    expect(
      File('${root.path}/models/tiny-e2b.gguf.part').existsSync(),
      isFalse,
    );
    expect(c.isCatalogModelReady(kGemma4E2BModelId), isFalse);
  });
}
