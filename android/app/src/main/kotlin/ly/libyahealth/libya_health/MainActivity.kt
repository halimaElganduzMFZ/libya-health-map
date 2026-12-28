package ly.libyahealth.libya_health

import android.content.Context
import android.content.Intent
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    private lateinit var locationBridge: LocationBridge
    private lateinit var reminderBridge: ReminderBridge
    private val keyAlias = "libya_health_session_key"
    private fun sessionKey(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(keyAlias, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(KeyGenParameterSpec.Builder(keyAlias,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
        return generator.generateKey()
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        locationBridge = LocationBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        reminderBridge = ReminderBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        flutterEngine.platformViewsController.registry.registerViewFactory("ly.libyahealth/journey_map", JourneyMapFactory(flutterEngine.dartExecutor.binaryMessenger))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ly.libyahealth/session")
            .setMethodCallHandler { call, result ->
                val prefs = getSharedPreferences("private_session", Context.MODE_PRIVATE)
                try {
                    when (call.method) {
                        "write" -> {
                            val token = call.arguments as? String ?: throw IllegalArgumentException()
                            require(token.matches(Regex("[a-f0-9]{64}")))
                            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                            cipher.init(Cipher.ENCRYPT_MODE, sessionKey())
                            val encrypted = cipher.doFinal(token.toByteArray(Charsets.UTF_8))
                            check(prefs.edit().putString("iv", Base64.encodeToString(cipher.iv, Base64.NO_WRAP))
                                .putString("value", Base64.encodeToString(encrypted, Base64.NO_WRAP)).commit())
                            result.success(null)
                        }
                        "read" -> {
                            val value = prefs.getString("value", null)
                            val iv = prefs.getString("iv", null)
                            if (value == null || iv == null) result.success(null)
                            else {
                                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                                cipher.init(Cipher.DECRYPT_MODE, sessionKey(), GCMParameterSpec(128, Base64.decode(iv, Base64.NO_WRAP)))
                                result.success(String(cipher.doFinal(Base64.decode(value, Base64.NO_WRAP)), Charsets.UTF_8))
                            }
                        }
                        "delete" -> { prefs.edit().clear().commit(); result.success(null) }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    if (call.method == "read") { prefs.edit().clear().commit(); result.success(null) }
                    else result.error("session_storage_failed", "Unable to store session", null)
                }
            }
    }
    override fun onRequestPermissionsResult(requestCode:Int,permissions:Array<out String>,grantResults:IntArray) {
        super.onRequestPermissionsResult(requestCode,permissions,grantResults)
        if (::locationBridge.isInitialized) locationBridge.permissionResult(requestCode)
        if (::reminderBridge.isInitialized) reminderBridge.permissionResult(requestCode)
    }
    override fun onPause() { if(::locationBridge.isInitialized)locationBridge.stop();super.onPause() }
    override fun onNewIntent(intent:Intent) { super.onNewIntent(intent);setIntent(intent);if(intent.getIntExtra("open_tab",-1)==3 && ::reminderBridge.isInitialized) reminderBridge.opened() }
}
