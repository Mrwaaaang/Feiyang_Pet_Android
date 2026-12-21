package com.mrwaaaang.feiyang_pet_android

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.util.Locale
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    private var pendingLocation: MethodChannel.Result? = null
    private var locationListener: LocationListener? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val locationTimeout = Runnable {
        val result = pendingLocation ?: return@Runnable
        finishLocationError(result, "TIMEOUT", "获取位置超时")
    }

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
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.mrwaaaang.feiyang_pet_android/location",
        ).setMethodCallHandler { call, result ->
            if (call.method != "getCurrentLocation") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            if (pendingLocation != null) {
                result.error("BUSY", "正在获取位置，请稍候", null)
                return@setMethodCallHandler
            }
            if (checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) != PackageManager.PERMISSION_GRANTED) {
                pendingLocation = result
                requestPermissions(arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION), LOCATION_PERMISSION_REQUEST)
                mainHandler.postDelayed(locationTimeout, 60_000L)
                return@setMethodCallHandler
            }
            fetchCurrentLocation(result)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != LOCATION_PERMISSION_REQUEST) return
        val result = pendingLocation ?: return
        mainHandler.removeCallbacks(locationTimeout)
        if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            pendingLocation = null
            fetchCurrentLocation(result)
        } else {
            finishLocationError(result, "PERMISSION_DENIED", "未获得位置权限")
        }
    }

    private fun fetchCurrentLocation(result: MethodChannel.Result) {
        pendingLocation = result
        val manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        var best: Location? = null
        val providers = listOf(
            LocationManager.NETWORK_PROVIDER,
            LocationManager.GPS_PROVIDER,
            LocationManager.PASSIVE_PROVIDER,
        )
        for (provider in providers) {
            try {
                val last = manager.getLastKnownLocation(provider)
                if (last != null && (best == null || last.time > best.time)) best = last
            } catch (_: SecurityException) {
            } catch (_: Exception) {
            }
        }
        if (best != null && System.currentTimeMillis() - best.time < 10 * 60 * 1000L) {
            finishLocation(result, best)
            return
        }
        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                finishLocation(result, location)
            }

            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}

            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
        }
        var requested = false
        for (provider in listOf(LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER)) {
            try {
                if (manager.isProviderEnabled(provider)) {
                    manager.requestLocationUpdates(provider, 1000L, 0f, listener, Looper.getMainLooper())
                    requested = true
                }
            } catch (_: SecurityException) {
            } catch (_: Exception) {
            }
        }
        if (requested) {
            locationListener = listener
            mainHandler.postDelayed(locationTimeout, 12_000L)
        } else if (best != null) {
            finishLocation(result, best)
        } else {
            finishLocationError(result, "UNAVAILABLE", "当前设备无法获取位置，请检查定位服务是否开启")
        }
    }

    private fun finishLocation(result: MethodChannel.Result, location: Location) {
        if (pendingLocation !== result) return
        mainHandler.removeCallbacks(locationTimeout)
        try {
            locationListener?.let {
                val manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
                manager.removeUpdates(it)
            }
        } catch (_: Exception) {
        }
        locationListener = null
        val latitude = location.latitude
        val longitude = location.longitude
        Thread {
            var city = ""
            try {
                @Suppress("DEPRECATION")
                val address = Geocoder(this@MainActivity, Locale.CHINA)
                    .getFromLocation(latitude, longitude, 1)
                    ?.firstOrNull()
                city = address?.locality ?: address?.subAdminArea ?: address?.adminArea ?: ""
            } catch (_: Exception) {
            }
            mainHandler.post {
                if (pendingLocation === result) {
                    pendingLocation = null
                    result.success(
                        mapOf(
                            "latitude" to latitude,
                            "longitude" to longitude,
                            "city" to city,
                        ),
                    )
                }
            }
        }.start()
    }

    private fun finishLocationError(result: MethodChannel.Result, code: String, message: String) {
        if (pendingLocation !== result) return
        pendingLocation = null
        mainHandler.removeCallbacks(locationTimeout)
        try {
            locationListener?.let {
                val manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
                manager.removeUpdates(it)
            }
        } catch (_: Exception) {
        }
        locationListener = null
        result.error(code, message, null)
    }

    companion object {
        private const val LOCATION_PERMISSION_REQUEST = 7821
    }
}
