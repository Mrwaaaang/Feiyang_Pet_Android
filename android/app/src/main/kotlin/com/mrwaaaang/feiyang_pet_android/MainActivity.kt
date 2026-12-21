package com.mrwaaaang.feiyang_pet_android

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.mrwaaaang.feiyang_pet_android/heic",
        ).setMethodCallHandler { call, result ->
            if (call.method != "convertToJpeg") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val bytes = call.argument<ByteArray>("bytes")
            if (bytes == null || bytes.isEmpty()) {
                result.error("INVALID_ARGUMENT", "缺少图片数据", null)
                return@setMethodCallHandler
            }
            try {
                val bitmap: Bitmap? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    val source = ImageDecoder.createSource(ByteBuffer.wrap(bytes))
                    ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
                        decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                        val width = info.size.width
                        val height = info.size.height
                        val longest = maxOf(width, height)
                        if (longest > 1280) {
                            val scale = 1280f / longest
                            decoder.setTargetSize(
                                (width * scale).roundToInt().coerceAtLeast(1),
                                (height * scale).roundToInt().coerceAtLeast(1),
                            )
                        }
                    }
                } else {
                    BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                }
                if (bitmap == null) {
                    result.error("DECODE_FAILED", "系统无法解码该 HEIC 图片（需要 Android 9+ 的 HEIF 支持）", null)
                    return@setMethodCallHandler
                }
                val out = ByteArrayOutputStream()
                bitmap.compress(Bitmap.CompressFormat.JPEG, 86, out)
                val jpeg = out.toByteArray()
                bitmap.recycle()
                result.success(jpeg)
            } catch (error: Throwable) {
                result.error("CONVERT_FAILED", error.message ?: "HEIC 图片转换失败", null)
            }
        }
    }
}
