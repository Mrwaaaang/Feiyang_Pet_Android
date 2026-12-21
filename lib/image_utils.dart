import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'heic_converter.dart';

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
Future<PreparedChatImage> prepareChatImage(Uint8List input, {String? name}) async {
  if (input.isEmpty) {
    throw const FormatException('图片内容为空。');
  }
  if (input.length > kMaxChatImageBytes) {
    throw const FormatException('图片文件过大（上限 30 MB），请选择较小的图片。');
  }
  // HEIC/HEIF（苹果高效格式）无法被纯 Dart 的 image 包解码：
  // 输入前先交给 Android 原生 ImageDecoder/BitmapFactory 转成 JPEG 字节。
  if (isHeicImageBytes(input, name: name)) {
    final converted = await convertHeicToJpeg(input);
    if (converted == null || converted.isEmpty) {
      throw const FormatException('当前设备无法解码 HEIC 图片，请在系统相册中另存为 JPG 后重试。');
    }
    input = converted;
  }
  final prepared = await compute(_prepareChatImageInIsolate, input);
  if (prepared == null) {
    throw const FormatException(
      '无法识别这张图片。请选择 JPG / PNG / WebP / HEIC 等常见格式。',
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
