import 'package:flutter/foundation.dart';

/// 模型文件托管在更新服务器的 /models/mobile/（与推荐 Gemma 3 1B 同目录）。
const String kMobileModelBaseUrl =
    'https://feiyangup.misakamikoto.com.cn/models/mobile';

const String kGemma3ModelId = 'gemma3-1b';
const String kGemma4E2BModelId = 'gemma4-e2b';
const String kCustomModelId = 'custom';

class ModelFileSpec {
  const ModelFileSpec({
    required this.fileName,
    required this.bytes,
    required this.sha256,
  });

  final String fileName;
  final int bytes;
  final String sha256;

  String get url => '$kMobileModelBaseUrl/$fileName';
}

/// 本地 GGUF 聊天模型档位：轻量纯文本 1B，以及为高性能手机准备的多模态 E2B。
class LocalModelSpec {
  const LocalModelSpec({
    required this.id,
    required this.name,
    required this.badge,
    required this.description,
    required this.requirements,
    required this.capabilities,
    required this.files,
    required this.contextSize,
    this.mmprojFile = false,
    this.recommended = false,
    this.multimodal = false,
  });

  final String id;
  final String name;
  final String badge;
  final String description;
  final String requirements;
  final String capabilities;
  final List<ModelFileSpec> files;
  final int contextSize;
  final bool mmprojFile;
  final bool recommended;
  final bool multimodal;

  ModelFileSpec get primaryFile => files.first;
  ModelFileSpec? get projectorFile =>
      mmprojFile && files.length > 1 ? files[1] : null;
  int get totalBytes => files.fold<int>(0, (sum, file) => sum + file.bytes);
  String get sizeLabel => formatModelBytes(totalBytes);
}

String formatModelBytes(num bytes) {
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

/// Gemma 3 1B 原文：https://huggingface.co/google/gemma-3-1b-it
/// 下载源：Feiyang update server /models/mobile/gemma-3-1b-it-Q4_K_M.gguf
const LocalModelSpec kGemma3Spec = LocalModelSpec(
  id: kGemma3ModelId,
  name: 'Gemma 3 1B',
  badge: '轻量 · 纯文字',
  description: '适合大多数手机的轻量文本模型：加载快、内存占用低，中文日常对话自然。仅支持文字输入，不能识别图片。',
  requirements: '可用内存 2 GB+ · 建议 Android 8+',
  capabilities: '文字对话 · 2048 上下文 · 约 4 线程',
  files: [
    ModelFileSpec(
      fileName: 'gemma-3-1b-it-Q4_K_M.gguf',
      bytes: 806058400,
      sha256:
          '2f8c3d137f2496dcb4019e17a50f2974b89c1be1a742db3c80cc86f91cafeeef',
    ),
  ],
  contextSize: 2048,
  recommended: true,
);

/// Gemma 4 E2B 官方 QAT 4-bit 模型 + Q8_0 视觉/多模态投影器（mmproj）。
/// 来源：https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF
/// 手机高配档：更强推理能力、支持图片输入（Gemma 4 原生的多模态能力）。
const LocalModelSpec kGemma4E2BSpec = LocalModelSpec(
  id: kGemma4E2BModelId,
  name: 'Gemma 4 E2B · 多模态',
  badge: '高性能手机 · 可看图',
  description:
      '为性能更好的手机准备的旗舰档：官方 Gemma 4 E2B 指令模型 + 视觉投影器（Q4_0 + Q8_0）。'
      '支持图片 + 文字输入，可看图问答、读题、翻译图中文字；比 Gemma 3 1B 更强。首次加载与下载较久。',
  requirements: '建议 8 GB+ 内存 · arm64-v8a · 可用存储 4 GB+',
  capabilities: '图片 + 文字 · 4096 上下文 · 多线程 CPU 推理',
  files: [
    ModelFileSpec(
      fileName: 'gemma-4-E2B-it-Q4_0.gguf',
      bytes: 2841481184,
      sha256:
          '8e30dff3ac4c8434c49a7036fa15564bdbb6044e42bf04550bf1a096ad7e6a52',
    ),
    ModelFileSpec(
      fileName: 'mmproj-gemma-4-E2B-it-Q8_0.gguf',
      bytes: 557368096,
      sha256:
          '042cc2561806cd3b5cb5efb25cab76911e3100c43cc09d854904f921924b1429',
    ),
  ],
  contextSize: 4096,
  mmprojFile: true,
  multimodal: true,
);

const List<LocalModelSpec> kModelCatalog = [kGemma3Spec, kGemma4E2BSpec];

LocalModelSpec? modelSpecById(String? id) {
  if (id == null) return null;
  for (final spec in kModelCatalog) {
    if (spec.id == id) return spec;
  }
  return null;
}

LocalModelSpec? modelSpecForFileName(String fileName) {
  for (final spec in kModelCatalog) {
    if (spec.primaryFile.fileName == fileName) return spec;
  }
  return null;
}

/// 仅用于调试输出，避免把 Uint8List 内容打进日志。
String describeImageBytes(Uint8List? bytes) =>
    bytes == null ? 'none' : '${bytes.length} bytes';
