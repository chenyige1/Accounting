package com.localledger.local_accounting

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.NoSuchAlgorithmException
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(
            messenger,
            "com.localledger.local_accounting/account_privacy",
            io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        ).setMethodCallHandler { call, result ->
            if (call.method != "derivePin") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val pin = call.argument<String>("pin")
            val salt = call.argument<ByteArray>("salt")
            if (pin == null || !pin.matches(Regex("[0-9]{6,12}")) || salt?.size != 16) {
                result.error("invalid_pin_input", "密码参数无效", null)
                return@setMethodCallHandler
            }
            // 与旧版使用相同的 PBKDF2 参数，在后台调用 Android 加密实现。
            val spec = PBEKeySpec(pin.toCharArray(), salt, 600_000, 256)
            try {
                val factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
                result.success(factory.generateSecret(spec).encoded)
            } catch (_: NoSuchAlgorithmException) {
                result.notImplemented()
            } catch (_: java.security.GeneralSecurityException) {
                result.error("pin_derivation_failed", "无法校验账户密码", null)
            } finally {
                spec.clearPassword()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.localledger.local_accounting/account_privacy"
        ).setMethodCallHandler(null)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
