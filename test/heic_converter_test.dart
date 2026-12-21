import 'dart:typed_data';

import 'package:feiyang_pet_android/heic_converter.dart';
import 'package:feiyang_pet_android/image_utils.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _ftyp(String brand) {
  return Uint8List.fromList(<int>[
    0, 0, 0, 24, ...'ftyp'.codeUnits, ...brand.codeUnits, ...List<int>.filled(8, 0),
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('识别 HEIC/HEIF 扩展名与 ftyp 品牌，普通图片不误判', () {
    expect(isHeicImageBytes(_ftyp('heic'), name: 'IMG_0001.HEIC'), isTrue);
    expect(isHeicImageBytes(_ftyp('heix'), name: 'photo.bin'), isTrue);
    expect(isHeicImageBytes(_ftyp('mif1'), name: 'IMG_0002'), isTrue);
    expect(isHeicImageBytes(Uint8List.fromList('not an image'.codeUnits), name: 'x.jpeg'), isFalse);
    expect(isHeicImageBytes(_ftyp('jp2 '), name: 'x.jpg'), isFalse);
    expect(isHeicImageBytes(Uint8List.fromList(<int>[]), name: 'photo.heif'), isTrue);
  });

  test('测试宿主没有原生 HEIC 解码通道时给出可读错误而非崩溃', () async {
    final fakeHeic = <int>[
      0, 0, 0, 24, ...'ftypheic'.codeUnits, ...List<int>.filled(16, 0),
    ];
    await expectLater(
      prepareChatImage(Uint8List.fromList(fakeHeic), name: 'IMG_0001.HEIC'),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('HEIC'))),
    );
  });
}
