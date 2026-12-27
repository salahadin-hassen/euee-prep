package com.sahelyon.eueeprep

import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Wraps the app's content key with an AES key held by the Android Keystore
 * (Decision 046). The Keystore key is generated on the phone, cannot be
 * exported, and is not included in backups, so a wrapped content key is
 * useless anywhere else.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        setUpClock(flutterEngine)
        setUpDevice(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                result.error("unavailable", "Android Keystore AES needs Android 6", null)
                return@setMethodCallHandler
            }
            val input = call.arguments as? ByteArray
            if (input == null) {
                result.error("bad_args", "bytes expected", null)
                return@setMethodCallHandler
            }
            try {
                when (call.method) {
                    "wrap" -> result.success(wrap(input))
                    "unwrap" -> result.success(unwrap(input))
                    else -> result.notImplemented()
                }
            } catch (e: KeyLostException) {
                result.error("lost", e.message, null)
            } catch (e: AEADBadTagException) {
                result.error("lost", e.javaClass.simpleName, null)
            } catch (e: KeyPermanentlyInvalidatedException) {
                result.error("lost", e.javaClass.simpleName, null)
            } catch (e: Exception) {
                // Perhaps only busy: the app must not replace its key for this.
                result.error("failed", e.javaClass.simpleName, null)
            }
        }
    }

    private fun setUpClock(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CLOCK_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                // Counts through sleep and ignores changes to the date and time.
                "elapsedRealtime" -> result.success(SystemClock.elapsedRealtime())
                else -> result.notImplemented()
            }
        }
    }

    // An unlocked account lives on one phone, which this id tells apart. Android
    // makes it for this app alone, and it stays the same after a reinstall.
    @SuppressLint("HardwareIds")
    private fun setUpDevice(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DEVICE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "id" -> result.success(Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID))
                "openTelegram" -> try {
                    startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://t.me/${call.arguments as String}")))
                    result.success(true)
                } catch (e: ActivityNotFoundException) {
                    result.success(false)
                }
                "share" -> try {
                    val send = Intent(Intent.ACTION_SEND).setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, call.arguments as String)
                    startActivity(Intent.createChooser(send, null))
                    result.success(true)
                } catch (e: ActivityNotFoundException) {
                    result.success(false)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun keyEncryptionKey(): SecretKey {
        val store = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        generator.init(
            KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build(),
        )
        return generator.generateKey()
    }

    /** Output: 12-byte IV followed by ciphertext and tag. */
    private fun wrap(plain: ByteArray): ByteArray {
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, keyEncryptionKey())
        return cipher.iv + cipher.doFinal(plain)
    }

    private fun unwrap(wrapped: ByteArray): ByteArray {
        if (wrapped.size <= IV_LENGTH + 16) throw KeyLostException("too short")
        val store = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        val key = store.getKey(ALIAS, null) as? SecretKey ?: throw KeyLostException("no key")
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, wrapped.copyOfRange(0, IV_LENGTH)))
        return cipher.doFinal(wrapped.copyOfRange(IV_LENGTH, wrapped.size))
    }

    /** The wrapped key can never be opened on this phone again. */
    private class KeyLostException(message: String) : Exception(message)

    companion object {
        private const val CHANNEL = "com.sahelyon.eueeprep/keystore"
        private const val DEVICE_CHANNEL = "com.sahelyon.eueeprep/device"
        private const val CLOCK_CHANNEL = "com.sahelyon.eueeprep/clock"
        private const val KEYSTORE = "AndroidKeyStore"
        private const val ALIAS = "euee_content_kek_v1"
        private const val TRANSFORMATION = "AES/GCM/NoPadding"
        private const val IV_LENGTH = 12
    }
}
