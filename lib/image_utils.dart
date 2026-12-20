import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

const int kMaxChatImageDimension = 1280;
const int kMaxChatImageBytes = 30 * 1024 * 1024;
const int kChatImageJpegQuality = 86;

/// 已经缩放、重新编码为 JPEG 的聊天图片，可直接送入 LlamaImageContent。
class PreparedChatImage {
  const PreparedChatImage({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}

/// 在后台 isolate 解码/旋转/缩小图片，避免手机相册大图阻塞 UI。
/// 输出最长边不超过 1280、JPEG 质量 86；保存后的聊天图片通常 < 1 MB。
Future<PreparedChatImage> prepareChatImage(Uint8List input) async {
  if (input.isEmpty) {
    throw const FormatException('图片内容为空。');
  }
  if (input.length > kMaxChatImageBytes) {
    throw const FormatException('图片文件过大（上限 30 MB），请选择较小的图片。');
  }
  final prepared = await compute(_prepareChatImageInIsolate, input);
  if (prepared == null) {
    throw const FormatException(
      '无法识别这张图片。请选择 JPG / PNG / WebP 等常见格式（HEIC 请先转成 JPG）。',
    );
  }
  return prepared;
}

PreparedChatImage? _prepareChatImageInIsolate(Uint8List input) {
  final decoded = img.decodeImage(input);
  if (decoded == null) return null;
  var image = img.bakeOrientation(decoded);
  final longest = math.max(image.width, image.height);
  if (longest > kMaxChatImageDimension) {
    final scale = kMaxChatImageDimension / longest;
    image = img.copyResize(
      image,
      width: math.max(1, (image.width * scale).round()),
      height: math.max(1, (image.height * scale).round()),
      interpolation: img.Interpolation.average,
    );
  }
  final encoded = img.encodeJpg(image, quality: kChatImageJpegQuality);
  return PreparedChatImage(
    bytes: Uint8List.fromList(encoded),
    width: image.width,
    height: image.height,
  );
}
