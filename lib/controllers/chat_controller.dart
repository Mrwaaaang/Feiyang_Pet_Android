import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:llamadart/llamadart.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

const String kMobileModelUrl =
    'https://feiyangup.misakamikoto.com.cn/models/mobile/gemma-3-1b-it-Q4_K_M.gguf';
const String kMobileModelName = 'Gemma 3 1B · Q4_K_M';
const int kMobileModelBytes = 806058400;
const String kDefaultChatPersonality = '温柔、自然、简洁，偶尔有点小傲娇，会认真帮用户解决问题。';

const String _baseSystemPrompt =
    '你是「飞扬娘」，住在用户 Android 手机里的离线 AI 小助手。'
    '用简体中文自然、简洁地回答；不确定时直接说明。';

/// 本地离线聊天：下载/加载 GGUF、流式生成、停止与多轮历史。
///
/// 推理完全在手机端 llama.cpp 中完成；只有首次下载模型权重会访问网络。
class ChatController extends ChangeNotifier {
  ChatController({http.Client Function()? httpClientFactory})
    : _httpClientFactory = httpClientFactory ?? http.Client.new;

  static const _prefsPersonality = 'chat.personality';
  static const _prefsModelPath = 'chat.modelPath';
  static const _maxContextMessages = 10;
  static const _maxTokens = 512;

  final http.Client Function() _httpClientFactory;
  SharedPreferences? _prefs;
  LlamaEngine? _engine;
  StreamSubscription<LlamaCompletionChunk>? _subscription;
  Completer<void>? _generationDone;
  http.Client? _downloadClient;

  final List<ChatMessage> _messages = [];
  String _personality = kDefaultChatPersonality;
  String? _modelPath;
  String? _loadedModelPath;
  String? _error;
  String? _notice;
  bool _loadingModel = false;
  bool _generating = false;
  bool _downloading = false;
  bool _importing = false;
  int _downloadReceived = 0;
  int _downloadTotal = 0;
  int _generationToken = 0;
  int _nextId = 1;
  bool _disposed = false;
  Directory? _modelsDir;

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  String get personality => _personality;
  bool get hasModelFile => _modelPath != null && File(_modelPath!).existsSync();
  String? get modelPath => _modelPath;
  String? get loadedModelPath => _loadedModelPath;
  String get modelFileName => _modelPath == null ? '' : p.basename(_modelPath!);
  bool get isModelLoaded => _engine != null && !_loadingModel;
  bool get loadingModel => _loadingModel;
  bool get generating => _generating;
  bool get downloading => _downloading;
  bool get importing => _importing;
  bool get busy => _loadingModel || _downloading || _importing;
  bool get canSend => isModelLoaded && !_generating && !_loadingModel;
  String? get error => _error;
  String? get notice => _notice;
  int get downloadReceived => _downloadReceived;
  int get downloadTotal => _downloadTotal;
  double? get downloadProgress {
    if (_downloadTotal <= 0) return null;
    return (_downloadReceived / _downloadTotal).clamp(0.0, 1.0);
  }

  String get systemPrompt {
    final custom = _personality.trim();
    if (custom.isEmpty) return _baseSystemPrompt;
    return '$_baseSystemPrompt\n\n'
        '【用户自定义性格（前置提示词，请优先遵守语气与说话方式；仍须诚实、不得编造）】\n'
        '$custom';
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final saved = _prefs!.getString(_prefsPersonality);
    if (saved != null && saved.trim().isNotEmpty) {
      _personality = saved.trim();
    }
    final root = await getApplicationSupportDirectory();
    _modelsDir = Directory(p.join(root.path, 'models'));
    await _modelsDir!.create(recursive: true);
    final savedPath = _prefs!.getString(_prefsModelPath);
    if (savedPath != null && File(savedPath).existsSync()) {
      _modelPath = savedPath;
    } else {
      // 如果之前下载过（但偏好丢失），自动识别应用目录里的第一个 GGUF。
      final files = _foundGgufFiles();
      if (files.isNotEmpty) _modelPath = files.first.path;
    }
    _notify();
  }

  List<File> _foundGgufFiles() {
    final dir = _modelsDir;
    if (dir == null || !dir.existsSync()) return const [];
    final files =
        dir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.toLowerCase().endsWith('.gguf'))
            .toList()
          ..sort((a, b) => b.lengthSync().compareTo(a.lengthSync()));
    return files;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> setPersonality(String value) async {
    final trimmed = value.trim();
    _personality = trimmed.isEmpty ? kDefaultChatPersonality : trimmed;
    await _prefs?.setString(_prefsPersonality, _personality);
    _notify();
  }

  Future<void> restoreDefaultPersonality() =>
      setPersonality(kDefaultChatPersonality);

  void clearMessages() {
    if (_generating) return;
    _messages.clear();
    _error = null;
    _notice = null;
    _notify();
  }

  void clearNotice() {
    if (_notice == null && _error == null) return;
    _notice = null;
    _error = null;
    _notify();
  }

  /// 下载内置推荐的 Gemma 3 1B GGUF 到应用私有目录，并自动加载。
  Future<void> downloadRecommendedModel() async {
    if (busy || _generating) return;
    final dir = _modelsDir;
    if (dir == null) {
      _error = '应用存储目录尚未准备好，请稍后再试。';
      _notify();
      return;
    }
    final fileName = p.basename(Uri.parse(kMobileModelUrl).path);
    final target = File(p.join(dir.path, fileName));
    if (target.existsSync() &&
        await target.length() >= kMobileModelBytes * 0.99) {
      _modelPath = target.path;
      await loadModelFromPath(target.path);
      return;
    }
    final part = File('${target.path}.part');
    _downloading = true;
    _error = null;
    _notice = null;
    _downloadReceived = 0;
    _downloadTotal = kMobileModelBytes;
    _notify();
    IOSink? sink;
    final client = _httpClientFactory();
    _downloadClient = client;
    try {
      final request = http.Request('GET', Uri.parse(kMobileModelUrl));
      request.headers['User-Agent'] =
          'Mozilla/5.0 (Linux; Android 15) FeiyangPet/1.0';
      request.headers['Accept'] = '*/*';
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('模型下载失败（HTTP ${response.statusCode}）');
      }
      if (response.contentLength != null && response.contentLength! > 0) {
        _downloadTotal = response.contentLength!;
      }
      if (part.existsSync()) await part.delete();
      sink = part.openWrite();
      var lastNotifyBytes = 0;
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 45),
      )) {
        sink.add(chunk);
        _downloadReceived += chunk.length;
        if (_downloadReceived - lastNotifyBytes >= 256 * 1024 ||
            _downloadReceived >= _downloadTotal) {
          lastNotifyBytes = _downloadReceived;
          _notify();
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (_downloadReceived < 1024 * 1024) {
        throw const HttpException('下载的模型文件不完整，请重试。');
      }
      if (target.existsSync()) await target.delete();
      await part.rename(target.path);
      _modelPath = target.path;
      await _prefs?.setString(_prefsModelPath, target.path);
    } on TimeoutException {
      _error = '下载超时，请检查网络后重试。';
    } on SocketException {
      _error = '无法连接模型下载服务器，请检查网络后重试。';
    } on HttpException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = '模型下载失败：${_friendlyError(e)}';
    } finally {
      try {
        await sink?.flush();
        await sink?.close();
      } catch (_) {}
      _downloadClient = null;
      client.close();
      _downloading = false;
      _notify();
    }
    if (_error == null && target.existsSync()) {
      await loadModelFromPath(target.path);
    } else {
      try {
        if (part.existsSync()) await part.delete();
      } catch (_) {}
    }
  }

  /// 把用户通过系统文件选择器挑出的 GGUF 复制到应用私有目录，随后加载。
  Future<void> importModelFromPath(String sourcePath) async {
    if (busy || _generating) return;
    final dir = _modelsDir;
    if (dir == null) return;
    final source = File(sourcePath);
    if (!source.existsSync() || !source.path.toLowerCase().endsWith('.gguf')) {
      _error = '请选择一个 .gguf 格式的本地模型文件。';
      _notify();
      return;
    }
    _importing = true;
    _error = null;
    _notice = null;
    _downloadTotal = 0;
    _notify();
    File? target;
    try {
      final name = p.basename(source.path);
      target = File(p.join(dir.path, name));
      if (source.absolute.path != target.absolute.path) {
        final total = await source.length();
        _downloadTotal = total;
        _downloadReceived = 0;
        final sink = target.openWrite();
        try {
          await for (final chunk in source.openRead()) {
            sink.add(chunk);
            _downloadReceived += chunk.length;
            _notify();
          }
          await sink.flush();
        } finally {
          await sink.close();
        }
      }
      _modelPath = target.path;
      await _prefs?.setString(_prefsModelPath, target.path);
    } catch (e) {
      _error = '导入本地模型失败：${_friendlyError(e)}';
      try {
        if (target != null && target.existsSync()) await target.delete();
      } catch (_) {}
    } finally {
      _importing = false;
      _downloadTotal = 0;
      _notify();
    }
    if (_error == null && target != null) {
      await loadModelFromPath(target.path);
    }
  }

  Future<void> loadModelFromPath(String path) async {
    if (_loadingModel || _generating || _downloading || _importing) return;
    final file = File(path);
    if (!file.existsSync()) {
      _error = '找不到模型文件：${p.basename(path)}';
      _notify();
      return;
    }
    _loadingModel = true;
    _error = null;
    _notice = '正在加载本地模型，请稍候…';
    _notify();
    LlamaEngine? next;
    try {
      final threads = math.min(4, math.max(2, Platform.numberOfProcessors));
      next = await LlamaEngine.load(
        LlamaModel(ModelSource.path(path)),
        params: ModelParams(
          contextSize: 2048,
          device: ComputeDevice.cpu,
          gpuLayers: 0,
          numberOfThreads: threads,
          numberOfThreadsBatch: threads,
        ),
      );
      final old = _engine;
      _engine = next;
      next = null;
      _loadedModelPath = path;
      _modelPath = path;
      _messages.clear();
      await _prefs?.setString(_prefsModelPath, path);
      _notice = null;
      if (old != null) {
        try {
          await old.dispose();
        } catch (_) {}
      }
    } on LlamaException catch (e) {
      _error = '模型加载失败：${_friendlyError(e)}';
    } catch (e) {
      _error = '模型加载失败：${_friendlyError(e)}';
    } finally {
      try {
        await next?.dispose();
      } catch (_) {}
      _loadingModel = false;
      _notify();
    }
  }

  Future<void> reloadModel() async {
    final path = _modelPath;
    if (path == null) return;
    if (_engine != null) {
      if (_generating) await stopGenerating();
      final old = _engine;
      _engine = null;
      _loadedModelPath = null;
      try {
        await old?.dispose();
      } catch (_) {}
      _notify();
    }
    await loadModelFromPath(path);
  }

  Future<void> unloadModel() async {
    if (_generating) await stopGenerating();
    final old = _engine;
    _engine = null;
    _loadedModelPath = null;
    _notice = null;
    _notify();
    try {
      await old?.dispose();
    } catch (_) {}
  }

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    final engine = _engine;
    if (text.isEmpty || _generating || _loadingModel) return;
    if (engine == null) {
      _error = '请先下载并加载一个本地模型。';
      _notify();
      return;
    }
    _error = null;
    _notice = null;
    _messages.add(ChatMessage(id: _nextId++, fromUser: true, text: text));
    _generating = true;
    final token = ++_generationToken;
    final done = Completer<void>();
    _generationDone = done;
    _notify();

    var assistantId = -1;
    var reply = '';
    int? completionTokens;
    final watch = Stopwatch()..start();

    final recent = _messages
        .take(_messages.length - 1)
        .where((m) => m.text.trim().isNotEmpty)
        .toList();
    final startIndex = math.max(0, recent.length - _maxContextMessages);
    final history = recent.sublist(startIndex);
    final promptMessages = <LlamaChatMessage>[
      LlamaChatMessage.fromText(role: LlamaChatRole.system, text: systemPrompt),
      for (final m in history)
        LlamaChatMessage.fromText(
          role: m.fromUser ? LlamaChatRole.user : LlamaChatRole.assistant,
          text: m.text,
        ),
      LlamaChatMessage.fromText(role: LlamaChatRole.user, text: text),
    ];

    try {
      final stream = engine.create(
        promptMessages,
        params: const GenerationParams(
          maxTokens: _maxTokens,
          temp: 0.7,
          topK: 40,
          topP: 0.9,
        ),
        enableThinking: false,
        chatTemplateKwargs: const {'enable_thinking': false},
      );
      _subscription = stream.listen(
        (chunk) {
          if (token != _generationToken) return;
          final usage = chunk.usage;
          if (usage != null) completionTokens = usage.completionTokens;
          if (chunk.choices.isEmpty) return;
          final piece = chunk.choices.first.delta.content;
          if (piece == null || piece.isEmpty) return;
          reply += piece;
          if (assistantId == -1) {
            assistantId = _nextId++;
            _messages.add(
              ChatMessage(
                id: assistantId,
                fromUser: false,
                text: reply,
                streaming: true,
              ),
            );
          } else {
            final idx = _messages.indexWhere((m) => m.id == assistantId);
            if (idx != -1) {
              _messages[idx] = _messages[idx].copyWith(text: reply);
            }
          }
          _notify();
        },
        onError: (Object e, StackTrace st) {
          if (token == _generationToken) {
            _error = '生成失败：${_friendlyError(e)}';
          }
          if (!done.isCompleted) done.complete();
        },
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
        cancelOnError: true,
      );
      await done.future;
      if (token != _generationToken) return;
      _subscription = null;
      _generating = false;
      final cleaned = reply.trim();
      if (assistantId == -1 || cleaned.isEmpty) {
        _error ??= reply.isEmpty ? '模型没有返回内容，请把问题说得更具体一些。' : '模型返回了空回答，请重试。';
        if (assistantId != -1) {
          _messages.removeWhere((m) => m.id == assistantId);
        }
      } else {
        watch.stop();
        final seconds = watch.elapsedMilliseconds / 1000;
        final parts = <String>[
          '${seconds.toStringAsFixed(1)} 秒',
          if (completionTokens != null) '$completionTokens tokens',
        ];
        final idx = _messages.indexWhere((m) => m.id == assistantId);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(
            text: cleaned,
            meta: parts.join(' · '),
            streaming: false,
          );
        }
      }
      _notify();
    } catch (e) {
      if (token == _generationToken) {
        _error = '生成失败：${_friendlyError(e)}';
        _generating = false;
        _subscription = null;
        final idx = _messages.lastIndexWhere((m) => m.id == assistantId);
        if (idx != -1 && reply.trim().isEmpty) {
          _messages.removeAt(idx);
        } else if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(
            text: reply.trim(),
            meta: '回答中断',
            streaming: false,
          );
        }
        _notify();
      }
    } finally {
      if (identical(_generationDone, done)) _generationDone = null;
    }
  }

  /// 停止当前生成；保留已经显示的部分并标记「已停止」。
  Future<void> stopGenerating() async {
    if (!_generating) return;
    _generationToken++;
    try {
      _engine?.cancelGeneration();
    } catch (_) {}
    final sub = _subscription;
    _subscription = null;
    if (sub != null) {
      try {
        await sub.cancel();
      } catch (_) {}
    }
    _generating = false;
    final idx = _messages.lastIndexWhere((m) => !m.fromUser && m.streaming);
    if (idx != -1) {
      _messages[idx] = _messages[idx].copyWith(meta: '已停止', streaming: false);
    }
    final done = _generationDone;
    _generationDone = null;
    if (done != null && !done.isCompleted) done.complete();
    _notify();
  }

  static String _friendlyError(Object error) {
    final text = error.toString();
    final cleaned = text.replaceFirst(RegExp(r'^[A-Za-z0-9_]+\(\d+\):\s*'), '');
    final short = cleaned.length > 700
        ? '${cleaned.substring(0, 700)}…'
        : cleaned;
    return short.isEmpty ? '未知错误' : short;
  }

  @override
  void dispose() {
    _disposed = true;
    _generationToken++;
    try {
      _downloadClient?.close();
    } catch (_) {}
    _downloadClient = null;
    try {
      _subscription?.cancel();
    } catch (_) {}
    _subscription = null;
    final done = _generationDone;
    if (done != null && !done.isCompleted) done.complete();
    _generationDone = null;
    final engine = _engine;
    _engine = null;
    if (engine != null) unawaited(engine.dispose());
    super.dispose();
  }
}
