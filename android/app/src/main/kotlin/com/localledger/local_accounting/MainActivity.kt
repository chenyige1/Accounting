package com.localledger.local_accounting

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.NoSuchAlgorithmException
import javax.crypto.Mac
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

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
            val legacy = call.argument<Boolean>("legacy") ?: false
            val iterations = call.argument<Int>("iterations") ?: 600_000
            if (pin == null || !pin.matches(Regex("[0-9]{6,12}")) ||
                salt?.size != 16 || iterations !in 60_000..600_000) {
                result.error("invalid_pin_input", "密码参数无效", null)
                return@setMethodCallHandler
            }
            try {
                if (legacy) {
                    val mac = Mac.getInstance("HmacSHA256")
                    mac.init(SecretKeySpec(pin.toByteArray(Charsets.UTF_8), "HmacSHA256"))
                    var block = mac.doFinal(salt + byteArrayOf(0, 0, 0, 1))
                    val digest = block.copyOf()
                    repeat(iterations - 1) {
                        block = mac.doFinal(block)
                        for (index in digest.indices) {
                            digest[index] =
                                (digest[index].toInt() xor block[index].toInt()).toByte()
                        }
                    }
                    result.success(digest)
                } else {
                    val spec = PBEKeySpec(pin.toCharArray(), salt, iterations, 256)
                    try {
                        val factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
                        result.success(factory.generateSecret(spec).encoded)
                    } finally {
                        spec.clearPassword()
                    }
                }
            } catch (_: NoSuchAlgorithmException) {
                result.notImplemented()
            } catch (_: java.security.GeneralSecurityException) {
                result.error("pin_derivation_failed", "无法校验账户密码", null)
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
