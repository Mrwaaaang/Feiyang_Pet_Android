import 'package:flutter/services.dart';

/// 设备大致位置（用于天气查询，不用于其他用途）。
class DevicePosition {
  const DevicePosition({
    required this.latitude,
    required this.longitude,
    this.city,
  });

  final double latitude;
  final double longitude;
  final String? city;
}

typedef DeviceLocationProvider = Future<DevicePosition?> Function();

/// 通过 Android 原生定位通道获取大致位置（首次会弹出系统位置权限请求）。
/// 用户拒绝、无定位服务或宿主测试环境没有实现时返回 null，由搜索层回退到默认城市/询问城市。
Future<DevicePosition?> getDeviceLocation() async {
  try {
    final map = await _channel.invokeMapMethod<String, dynamic>('getCurrentLocation');
    if (map == null) return null;
    final lat = map['latitude'];
    final lon = map['longitude'];
    if (lat is! num || lon is! num) return null;
    final city = map['city'];
    return DevicePosition(
      latitude: lat.toDouble(),
      longitude: lon.toDouble(),
      city: city is String && city.trim().isNotEmpty ? city.trim() : null,
    );
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

const MethodChannel _channel = MethodChannel(
  'com.mrwaaaang.feiyang_pet_android/location',
);
