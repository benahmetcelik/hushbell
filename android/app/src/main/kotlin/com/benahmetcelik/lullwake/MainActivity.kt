package com.benahmetcelik.lullwake

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lullwake/vibe").setMethodCallHandler { call, result ->
            if (call.method != "pulse") { result.notImplemented(); return@setMethodCallHandler }
            val ms = (call.argument<Int>("ms") ?: 200).toLong()
            val amp = call.argument<Int>("amp") ?: 128
            val v: Vibrator? = if (Build.VERSION.SDK_INT >= 31)
                (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
            else @Suppress("DEPRECATION") (getSystemService(Context.VIBRATOR_SERVICE) as Vibrator)
            if (v == null || !v.hasVibrator()) { result.error("none", "no vibrator", null); return@setMethodCallHandler }
            val a = if (v.hasAmplitudeControl()) amp.coerceIn(1, 255) else VibrationEffect.DEFAULT_AMPLITUDE
            v.vibrate(VibrationEffect.createOneShot(ms, a))
            result.success(null)
        }
    }
}
