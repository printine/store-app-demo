package com.printine.index

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.os.Build
import android.content.Intent
import android.security.KeyPairGeneratorSpec
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import java.io.File
import java.math.BigInteger
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.Calendar
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec
import javax.security.auth.x500.X500Principal

class MainActivity: FlutterActivity() {
    private val storageQueue = Executors.newSingleThreadExecutor()
    private var paymentChannel: MethodChannel? = null
    private var pendingPaymentReturn: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        paymentChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.printine/payment_browser").also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method == "takeReturn") {
                    result.success(pendingPaymentReturn ?: paymentReturn(intent))
                    pendingPaymentReturn = null
                    intent?.data = null
                } else result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.printine/session_store")
            .setMethodCallHandler { call, result ->
                val scope = call.argument<String>("scope")
                val value = call.argument<String>("value")
                if (scope.isNullOrEmpty() || scope.length > 512 ||
                    call.method !in listOf("read", "write", "delete") ||
                    (call.method == "write" && (value == null || value.toByteArray().size > 4096))) {
                    result.error("invalid_request", null, null)
                    return@setMethodCallHandler
                }
                storageQueue.execute {
                    try {
                        val directory = File(noBackupFilesDir, "sessions-v1")
                        check(directory.isDirectory || directory.mkdirs())
                        val digest = MessageDigest.getInstance("SHA-256")
                            .digest(scope.toByteArray(Charsets.UTF_8))
                            .joinToString("") { "%02x".format(it) }
                        val file = AtomicFile(File(directory, digest))
                        val output: String? = when (call.method) {
                            "read" -> {
                                if (!file.baseFile.exists() && !File(file.baseFile.path + ".bak").exists()) null
                                else {
                                    val bytes = file.readFully()
                                    check(bytes.size in 30..8192 && bytes[0] == 1.toByte())
                                    val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                                    cipher.init(Cipher.DECRYPT_MODE, sessionKey(directory),
                                        GCMParameterSpec(128, bytes.copyOfRange(1, 13)))
                                    cipher.updateAAD(scope.toByteArray(Charsets.UTF_8))
                                    String(cipher.doFinal(bytes.copyOfRange(13, bytes.size)), Charsets.UTF_8)
                                }
                            }
                            "write" -> {
                                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                                cipher.init(Cipher.ENCRYPT_MODE, sessionKey(directory))
                                check(cipher.iv.size == 12)
                                cipher.updateAAD(scope.toByteArray(Charsets.UTF_8))
                                atomicWrite(file, byteArrayOf(1) + cipher.iv +
                                    cipher.doFinal(value!!.toByteArray(Charsets.UTF_8)))
                                null
                            }
                            else -> {
                                file.delete()
                                check(!file.baseFile.exists())
                                null
                            }
                        }
                        runOnUiThread { result.success(output) }
                    } catch (_: Exception) {
                        // Never send key material, ciphertext or platform exception text to Dart/logs.
                        runOnUiThread { result.error("secure_store_unavailable", null, null) }
                    }
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        paymentReturn(intent)?.let { url ->
            pendingPaymentReturn = url
            paymentChannel?.invokeMethod("returned", mapOf("url" to url))
        }
    }

    private fun paymentReturn(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        val uri = intent.data ?: return null
        val custom = uri.scheme == "com.printine.index" && uri.host == "checkout" && uri.port == -1 &&
            uri.path in listOf("/success", "/cancel")
        val verified = uri.scheme == "https" && uri.host == "demo.printine.dev" && uri.port in listOf(-1, 443) &&
            uri.path == "/api/store/checkout/app-return"
        return uri.toString().takeIf { (custom || verified) && uri.userInfo == null && uri.fragment == null && it.length <= 2048 }
    }

    private fun atomicWrite(file: AtomicFile, bytes: ByteArray) {
        val stream = file.startWrite()
        try {
            stream.write(bytes)
            file.finishWrite(stream)
        } catch (error: Exception) {
            file.failWrite(stream)
            throw error
        }
    }

    @Suppress("DEPRECATION")
    private fun sessionKey(directory: File): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val alias = "$packageName.sessions.aes.v1"
            if (!store.containsAlias(alias)) {
                KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
                    init(KeyGenParameterSpec.Builder(alias,
                        KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                        .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                        .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                        .setKeySize(256).build())
                    generateKey()
                }
            }
            return store.getKey(alias, null) as SecretKey
        }
        // Android 5.x cannot generate an AES key in AndroidKeyStore. Wrap a
        // random AES key with its non-exportable RSA key; no plaintext on disk.
        val alias = "$packageName.sessions.rsa.v1"
        if (!store.containsAlias(alias)) {
            val start = Calendar.getInstance()
            val end = Calendar.getInstance().apply { add(Calendar.YEAR, 50) }
            KeyPairGenerator.getInstance("RSA", "AndroidKeyStore").apply {
                initialize(KeyPairGeneratorSpec.Builder(this@MainActivity)
                    .setAlias(alias).setKeySize(2048)
                    .setSubject(X500Principal("CN=Printine Session"))
                    .setSerialNumber(BigInteger.ONE)
                    .setStartDate(start.time).setEndDate(end.time).build())
                generateKeyPair()
            }
        }
        val wrapped = AtomicFile(File(directory, "wrapped-aes-key"))
        val cipher = Cipher.getInstance("RSA/ECB/PKCS1Padding")
        val bytes = if (wrapped.baseFile.exists() || File(wrapped.baseFile.path + ".bak").exists()) {
            cipher.init(Cipher.DECRYPT_MODE, store.getKey(alias, null))
            cipher.doFinal(wrapped.readFully())
        } else {
            val secret = ByteArray(32).also { SecureRandom().nextBytes(it) }
            cipher.init(Cipher.ENCRYPT_MODE, store.getCertificate(alias).publicKey)
            atomicWrite(wrapped, cipher.doFinal(secret))
            secret
        }
        return SecretKeySpec(bytes, "AES")
    }
}
