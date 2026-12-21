import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 通过 Android 原生 ImageDecoder / BitmapFactory 把 HEIC/HEIF 解码成 JPEG。
/// 仅用于 Android 原生端；宿主测试环境没有实现时返回 null，由调用方报可读错误。
Future<Uint8List?> convertHeicToJpeg(Uint8List bytes) async {
  if (kIsWeb) return null;
  try {
    return await _channel.invokeMethod<Uint8List>('convertToJpeg', {'bytes': bytes});
  } on MissingPluginException {
    return null;
  } on PlatformException catch (error) {
    throw FormatException(error.message ?? 'HEIC 图片转换失败。');
  }
}

const MethodChannel _channel = MethodChannel(
  'com.mrwaaaang.feiyang_pet_android/heic',
);

/// 判断文件内容/名称是否 HEIC/HEIF（ftyp box 品牌或扩展名）。
bool isHeicImageBytes(Uint8List input, {String? name}) {
  final lower = (name ?? '').toLowerCase();
  if (lower.endsWith('.heic') || lower.endsWith('.heif')) return true;
  if (input.length < 12) return false;
  String ascii(int start) => String.fromCharCodes(input.sublist(start, start + 4)).toLowerCase();
  if (ascii(4) != 'ftyp') return false;
  return const {
    'heic',
    'heix',
    'hevc',
    'hevx',
    'heim',
    'heis',
    'hevm',
    'hevs',
    'mif1',
    'msf1',
  }.contains(ascii(8));
}
