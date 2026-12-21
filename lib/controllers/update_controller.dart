import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 当前 Android 版本（与 pubspec.yaml 的 versionName/versionCode 保持一致）。
const String kAppVersion = '1.3.6';
const int kAppBuild = 10;

/// 与桌面版相同的更新服务器主地址。
const String kDefaultUpdateServer = 'https://feiyangup.misakamikoto.com.cn';
const String kAndroidUpdatePath = '/api/update/android/stable.json';

/// 与桌面版共用的清单签名密钥 ID 与 Ed25519 公钥。
const String kUpdateKeyId = 'feiyang-local-v1';
const String kUpdatePublicKeyBase64 =
    'e43v4RfO/2xtdhXxGpdnhRxZ1TgckdZzt0SPsfdOXI8=';

class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

enum UpdatePhase {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  readyToInstall,
  error,
}

/// 验证 `{keyId, payload(base64), signature(base64)}` 更新清单封装。
/// 签名覆盖 payload 的原始字节；先验签，再解析 JSON。
class UpdateEnvelopeVerifier {
  const UpdateEnvelopeVerifier({
    this.publicKeys = const <String, String>{
      kUpdateKeyId: kUpdatePublicKeyBase64,
    },
  });

  final Map<String, String> publicKeys;

  Future<Map<String, dynamic>> verify(String rawEnvelope) async {
    final Object? wrapper;
    try {
      wrapper = jsonDecode(rawEnvelope);
    } on FormatException {
      throw const UpdateException('更新清单不是有效的 JSON。');
    }
    if (wrapper is! Map<String, dynamic>) {
      throw const UpdateException('更新清单格式无效。');
    }
    final keyId = wrapper['keyId'];
    final payloadText = wrapper['payload'];
    final signatureText = wrapper['signature'];
    if (keyId is! String ||
        payloadText is! String ||
        signatureText is! String) {
      throw const UpdateException('更新清单缺少签名信息。');
    }
    final publicKeyText = publicKeys[keyId];
    if (publicKeyText == null) {
      throw UpdateException('更新清单使用了未知签名密钥：$keyId');
    }

    final Uint8List payload;
    final Uint8List signatureBytes;
    final Uint8List publicKeyBytes;
    try {
      payload = base64Decode(payloadText);
      signatureBytes = base64Decode(signatureText);
      publicKeyBytes = base64Decode(publicKeyText);
    } on FormatException {
      throw const UpdateException('更新清单签名编码无效。');
    }
    if (publicKeyBytes.length != 32 || signatureBytes.length != 64) {
      throw const UpdateException('更新清单签名长度无效。');
    }

    final bool valid;
    try {
      valid = await Ed25519().verify(
        payload,
        signature: Signature(
          signatureBytes,
          publicKey: SimplePublicKey(publicKeyBytes, type: KeyPairType.ed25519),
        ),
      );
    } catch (_) {
      throw const UpdateException('更新清单签名校验失败。');
    }
    if (!valid) {
      throw const UpdateException('更新清单签名校验失败，已拒绝该清单。');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(payload));
    } on FormatException {
      throw const UpdateException('更新清单正文不是有效的 JSON。');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const UpdateException('更新清单正文格式无效。');
    }
    return decoded;
  }
}

class AndroidUpdateManifest {
  const AndroidUpdateManifest({
    required this.version,
    required this.build,
    required this.minSupportedBuild,
    required this.publishedAt,
    required this.notes,
    required this.packageUrl,
    required this.packageSha256,
    required this.packageSize,
  });

  factory AndroidUpdateManifest.fromPayload(
    Map<String, dynamic> json, {
    required Uri serverBase,
    String expectedPlatform = 'android',
  }) {
    final platform = json['platform'];
    if (platform is String && platform != expectedPlatform) {
      throw UpdateException('更新清单平台不匹配：$platform（需要 $expectedPlatform）');
    }
    final version = json['version'];
    if (version is! String || version.trim().isEmpty) {
      throw const UpdateException('更新清单缺少版本号。');
    }
    final buildValue = json['build'];
    if (buildValue is! num ||
        buildValue.toInt() <= 0 ||
        buildValue.toInt() != buildValue) {
      throw const UpdateException('更新清单的构建号无效。');
    }
    final minValue = json['minSupportedBuild'];
    final minSupported = minValue is num ? minValue.toInt() : 0;
    final notesValue = json['notes'];
    if (notesValue != null && notesValue is! List) {
      throw const UpdateException('更新说明格式无效。');
    }
    final notes = <String>[
      if (notesValue is List)
        for (final line in notesValue)
          if (line is String && line.trim().isNotEmpty) line.trim(),
    ];
    final package = json['package'];
    if (package is! Map<String, dynamic>) {
      throw const UpdateException('更新清单缺少 APK 包信息。');
    }
    final rawUrl = package['url'];
    if (rawUrl is! String || rawUrl.trim().isEmpty) {
      throw const UpdateException('更新清单缺少 APK 下载地址。');
    }
    final Uri resolved;
    try {
      resolved = serverBase.resolve(rawUrl.trim());
    } on FormatException {
      throw const UpdateException('更新清单的 APK 下载地址无效。');
    }
    if ((resolved.scheme != 'https' && resolved.scheme != 'http') ||
        resolved.host.isEmpty) {
      throw const UpdateException('更新清单的 APK 下载地址不是有效的 HTTP(S) 地址。');
    }
    final sha = package['sha256'];
    if (sha is! String || !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(sha)) {
      throw const UpdateException('更新清单的 APK SHA-256 无效。');
    }
    final sizeValue = package['size'];
    if (sizeValue is! num || sizeValue.toInt() <= 0) {
      throw const UpdateException('更新清单的 APK 大小无效。');
    }
    return AndroidUpdateManifest(
      version: version.trim(),
      build: buildValue.toInt(),
      minSupportedBuild: minSupported,
      publishedAt: json['publishedAt'] is String
          ? json['publishedAt'] as String
          : '',
      notes: notes,
      packageUrl: resolved.toString(),
      packageSha256: sha.toLowerCase(),
      packageSize: sizeValue.toInt(),
    );
  }

  final String version;
  final int build;
  final int minSupportedBuild;
  final String publishedAt;
  final List<String> notes;
  final String packageUrl;
  final String packageSha256;
  final int packageSize;
}

/// Android 应用内更新：与桌面版同地址、同一把 Ed25519 清单签名密钥。
class UpdateController extends ChangeNotifier {
  UpdateController({
    http.Client? client,
    SharedPreferences? preferences,
    Future<Directory> Function()? downloadsDirectory,
    Future<String?> Function(String path)? installer,
    this.verifier = const UpdateEnvelopeVerifier(),
    this.currentVersion = kAppVersion,
    this.currentBuild = kAppBuild,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _prefs = preferences,
       _downloadsDirectory =
           downloadsDirectory ?? getApplicationDocumentsDirectory,
       _installer = installer ?? _defaultInstaller;

  static const _prefsServerKey = 'update.serverUrl';

  final http.Client _client;
  final bool _ownsClient;
  SharedPreferences? _prefs;
  final Future<Directory> Function() _downloadsDirectory;
  final Future<String?> Function(String path) _installer;
  final UpdateEnvelopeVerifier verifier;
  final String currentVersion;
  final int currentBuild;

  String _serverUrl = kDefaultUpdateServer;
  bool _initialized = false;
  bool _busy = false;
  bool _disposed = false;
  UpdatePhase _phase = UpdatePhase.idle;
  String? _error;
  String? _notice;
  AndroidUpdateManifest? _latest;
  double? _progress;
  String? _downloadedPath;
  String? _downloadedVersion;
  int? _downloadedBuild;

  String get serverUrl => _serverUrl;
  String get manifestUrl => '$_serverUrl$kAndroidUpdatePath';
  bool get initialized => _initialized;
  bool get busy => _busy;
  UpdatePhase get phase => _phase;
  String? get error => _error;
  String? get notice => _notice;
  AndroidUpdateManifest? get latest => _latest;
  double? get progress => _progress;
  String? get downloadedPath => _downloadedPath;
  String? get downloadedVersion => _downloadedVersion;
  int? get downloadedBuild => _downloadedBuild;
  bool get updateAvailable => _latest != null && _latest!.build > currentBuild;
  bool get upToDate => _latest != null && _latest!.build <= currentBuild;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    if (_initialized) return;
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final saved = _prefs!.getString(_prefsServerKey);
      if (saved != null && _isValidServerUrl(saved)) {
        _serverUrl = _normalizeServerUrl(saved);
      }
    } catch (_) {
      // 配置读取失败不影响默认服务器地址。
    }
    _initialized = true;
    _notify();
  }

  bool _isValidServerUrl(String raw) {
    try {
      _normalizeServerUrl(raw);
      return true;
    } on UpdateException {
      return false;
    }
  }

  String _normalizeServerUrl(String raw) {
    var text = raw.trim();
    if (text.isEmpty) throw const UpdateException('请填写更新服务器地址。');
    if (!text.contains('://')) text = 'https://$text';
    final parsed = Uri.tryParse(text);
    if (parsed == null ||
        !(parsed.scheme == 'https' || parsed.scheme == 'http') ||
        parsed.host.isEmpty) {
      throw const UpdateException('更新服务器地址无效，请输入 http(s):// 开头的地址。');
    }
    var path = parsed.path.replaceAll(RegExp(r'/+$'), '');
    if (path.endsWith(kAndroidUpdatePath)) {
      path = path.substring(0, path.length - kAndroidUpdatePath.length);
      path = path.replaceAll(RegExp(r'/+$'), '');
    }
    final normalized = parsed
        .replace(path: path, query: null, fragment: null)
        .toString();
    return normalized.replaceAll(RegExp(r'/+$'), '');
  }

  Future<void> setServerUrl(String raw) async {
    final normalized = _normalizeServerUrl(raw);
    _prefs ??= await SharedPreferences.getInstance();
    final ok = await _prefs!.setString(_prefsServerKey, normalized);
    if (!ok) throw const UpdateException('无法保存更新服务器地址。');
    _serverUrl = normalized;
    _latest = null;
    _error = null;
    _notice = null;
    _phase = UpdatePhase.idle;
    _progress = null;
    _notify();
  }

  Future<void> resetServerUrl() => setServerUrl(kDefaultUpdateServer);

  Future<bool> checkForUpdate() async {
    if (_busy) return false;
    _busy = true;
    _error = null;
    _notice = null;
    _phase = UpdatePhase.checking;
    _progress = null;
    _notify();
    try {
      final response = await _client
          .get(
            Uri.parse(manifestUrl),
            headers: const {
              'Accept': 'application/json',
              'User-Agent': 'FeiyangPet-Android/$kAppVersion',
            },
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw UpdateException('更新服务器返回 HTTP ${response.statusCode}。');
      }
      final payload = await verifier.verify(utf8.decode(response.bodyBytes));
      final manifest = AndroidUpdateManifest.fromPayload(
        payload,
        serverBase: Uri.parse('$_serverUrl/'),
      );
      _latest = manifest;
      if (manifest.build > currentBuild) {
        _phase = UpdatePhase.available;
        // 若已下载的正是这份更新且文件仍在，直接进入可安装状态。
        final path = _downloadedPath;
        if (path != null &&
            _downloadedBuild == manifest.build &&
            await _isExistingDownloadValid(path, manifest)) {
          _progress = 1;
          _phase = UpdatePhase.readyToInstall;
        } else {
          final existing = await _targetFileFor(manifest);
          if (await _isExistingDownloadValid(existing.path, manifest)) {
            _downloadedPath = existing.path;
            _downloadedVersion = manifest.version;
            _downloadedBuild = manifest.build;
            _progress = 1;
            _phase = UpdatePhase.readyToInstall;
          }
        }
      } else {
        _phase = UpdatePhase.upToDate;
        _notice = '当前已是最新版本。';
      }
      _busy = false;
      _notify();
      return manifest.build > currentBuild;
    } catch (error) {
      _busy = false;
      _phase = UpdatePhase.error;
      _error = _friendlyError(error, '检查更新失败');
      _notify();
      return false;
    }
  }

  Future<File> _targetFileFor(AndroidUpdateManifest manifest) async {
    final documents = await _downloadsDirectory();
    final safeVersion = manifest.version.replaceAll(
      RegExp(r'[^a-zA-Z0-9._-]'),
      '_',
    );
    return File(
      '${documents.path}${Platform.pathSeparator}updates'
      '${Platform.pathSeparator}FeiyangPet-Android-v$safeVersion.apk',
    );
  }

  Future<bool> _isExistingDownloadValid(
    String path,
    AndroidUpdateManifest manifest,
  ) async {
    final file = File(path);
    if (!await file.exists()) return false;
    if (await file.length() != manifest.packageSize) return false;
    return await _sha256OfFile(path) == manifest.packageSha256;
  }

  Future<void> downloadUpdate() async {
    final manifest = _latest;
    if (manifest == null || manifest.build <= currentBuild) {
      _error = '请先检查更新，获取可用的新版本。';
      _phase = UpdatePhase.error;
      _notify();
      return;
    }
    if (_busy) return;
    _busy = true;
    _error = null;
    _notice = null;
    _phase = UpdatePhase.downloading;
    _progress = 0;
    _notify();

    File? part;
    IOSink? sink;
    try {
      final target = await _targetFileFor(manifest);
      final updatesDir = target.parent;
      await updatesDir.create(recursive: true);
      if (await _isExistingDownloadValid(target.path, manifest)) {
        await _markReady(target.path, manifest);
        return;
      }
      if (await target.exists()) await target.delete();
      part = File('${target.path}.part');
      if (await part.exists()) await part.delete();

      final request = http.Request('GET', Uri.parse(manifest.packageUrl));
      request.headers['User-Agent'] = 'FeiyangPet-Android/$kAppVersion';
      request.headers['Accept'] = 'application/octet-stream';
      final response = await _client
          .send(request)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        await response.stream.drain<void>();
        throw UpdateException('下载更新包失败：HTTP ${response.statusCode}。');
      }
      sink = part.openWrite();
      var received = 0;
      var lastNotified = 0;
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 60),
      )) {
        received += chunk.length;
        if (received > manifest.packageSize) {
          throw const UpdateException('更新包大小超出清单声明，已中止下载。');
        }
        sink.add(chunk);
        if (received - lastNotified >= 256 * 1024) {
          lastNotified = received;
          _progress = received / manifest.packageSize;
          _notify();
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (received != manifest.packageSize) {
        throw UpdateException(
          '更新包大小不符：收到 $received 字节，应为 ${manifest.packageSize} 字节。',
        );
      }
      final digest = await _sha256OfFile(part.path);
      if (digest != manifest.packageSha256) {
        throw const UpdateException('更新包 SHA-256 校验失败，已删除下载文件。');
      }
      if (await target.exists()) await target.delete();
      await part.rename(target.path);
      part = null;
      await _markReady(target.path, manifest);
    } catch (error) {
      try {
        await sink?.close();
      } catch (_) {}
      if (part != null) {
        try {
          if (await part.exists()) await part.delete();
        } catch (_) {}
      }
      _busy = false;
      _phase = UpdatePhase.error;
      _progress = null;
      _error = _friendlyError(error, '下载更新失败');
      _notify();
    }
  }

  Future<void> _markReady(String path, AndroidUpdateManifest manifest) async {
    _downloadedPath = path;
    _downloadedVersion = manifest.version;
    _downloadedBuild = manifest.build;
    _busy = false;
    _progress = 1;
    _notice = null;
    _error = null;
    _phase = UpdatePhase.readyToInstall;
    _notify();
  }

  Future<void> installDownloaded() async {
    final path = _downloadedPath;
    if (path == null || !await File(path).exists()) {
      _error = '没有已下载的更新包，请先检查并下载更新。';
      _phase = UpdatePhase.error;
      _notify();
      return;
    }
    _error = null;
    _notice = '已打开系统安装器，请按提示确认安装。';
    _notify();
    try {
      final message = await _installer(path);
      if (message != null && message.isNotEmpty) {
        _notice = null;
        _error = '无法打开安装器：$message（请允许本应用「安装未知应用」后重试）';
        _phase = UpdatePhase.error;
      } else {
        _phase = UpdatePhase.readyToInstall;
      }
    } catch (error) {
      _notice = null;
      _error = '无法打开安装器：$error（请允许本应用「安装未知应用」后重试）';
      _phase = UpdatePhase.error;
    }
    _notify();
  }

  static Future<String?> _defaultInstaller(String path) async {
    final result = await OpenFilex.open(
      path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type == ResultType.done) return null;
    return result.message.trim().isEmpty
        ? '安装器返回 ${result.type.name}'
        : result.message;
  }

  static Future<String> _sha256OfFile(String path) async {
    final digest = await sha256.bind(File(path).openRead()).first;
    return digest.toString();
  }

  static String _friendlyError(Object error, String fallback) {
    final raw = error is UpdateException
        ? error.message
        : error is TimeoutException
        ? '请求超时，请检查网络或更新服务器地址。'
        : error is SocketException
        ? '无法连接更新服务器，请检查网络或地址。'
        : '$fallback：$error';
    final cleaned = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.length > 360 ? '${cleaned.substring(0, 360)}…' : cleaned;
  }

  @override
  void dispose() {
    _disposed = true;
    if (_ownsClient) _client.close();
    super.dispose();
  }
}
