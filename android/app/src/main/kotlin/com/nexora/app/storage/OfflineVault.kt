package com.nexora.app.storage

import android.annotation.TargetApi
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.system.Os
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.security.KeyStore
import java.util.concurrent.Executors
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Rebuildable, app-private snapshots. Never fall back to plaintext storage. */
class OfflineVault(context: Context, messenger: BinaryMessenger) {
    private companion object {
        // A single queue keeps sign-out purges ordered across Activity recreation.
        val worker = Executors.newSingleThreadExecutor()
        val validName = Regex("[a-z0-9_]{1,150}")
        const val ALIAS = "com.nexora.offline.v1"
        const val VERSION: Byte = 1
        const val IV_BYTES = 12
        const val TAG_BYTES = 16
        const val HEADER = 1 + 8 + IV_BYTES
        const val OVERHEAD = HEADER + TAG_BYTES
        const val ITEM_LIMIT = 3 * 1024 * 1024
        const val MAX_INPUT = 8 * 1024 * 1024
        const val MAX_THUMB = 180 * 1024
        const val MAX_EDGE = 720
        const val CAPACITY = 64L * 1024 * 1024
        const val MAX_AGE = 7L * 24 * 60 * 60 * 1000
    }

    private val channel = MethodChannel(messenger, "com.nexora.app/vault")
    private val main = Handler(Looper.getMainLooper())
    private val app = context.applicationContext
    private val folder by lazy { File(app.noBackupFilesDir, "offline-v1") }
    private var disposed = false

    init {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            worker.execute {
                try {
                    if (folder.exists()) prune(System.currentTimeMillis(), 0)
                } catch (_: Exception) {
                    // Enforce expiry again on each access.
                }
            }
        }
        channel.setMethodCallHandler { call, reply ->
            if (call.method !in listOf("read", "write", "deletePrefix", "thumbnail")) {
                reply.notImplemented()
                return@setMethodCallHandler
            }
            worker.execute {
                try {
                    if (call.method == "thumbnail") {
                        val bytes = requireNotNull(call.argument<ByteArray>("bytes"))
                        val result = thumbnail(bytes)
                        main.post { if (!disposed) reply.success(result) }
                        return@execute
                    }
                    val deleting = call.method == "deletePrefix"
                    val name = requireNotNull(call.argument<String>(if (deleting) "prefix" else "key"))
                    require(validName.matches(name) || (deleting && name.isEmpty()))
                    val result: Any? = when {
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ->
                            if (call.method == "read") null else deleting
                        deleting -> {
                            if (folder.exists()) {
                                entries().filter { it.name.startsWith(name) }.forEach { remove(it) }
                            }
                            true
                        }
                        call.method == "write" -> {
                            val bytes = requireNotNull(call.argument<ByteArray>("bytes"))
                            require(bytes.size <= ITEM_LIMIT)
                            store(name, bytes)
                            true
                        }
                        else -> load(name)
                    }
                    main.post { if (!disposed) reply.success(result) }
                } catch (_: Exception) {
                    main.post {
                        if (!disposed) reply.error("offline_vault", "Offline storage unavailable", null)
                    }
                }
            }
        }
    }

    fun dispose() {
        disposed = true
        channel.setMethodCallHandler(null)
    }

    private fun thumbnail(bytes: ByteArray): ByteArray? {
        if (bytes.size !in 1..MAX_INPUT) return null
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
        val width = options.outWidth
        val height = options.outHeight
        if (width !in 1..16384 || height !in 1..16384 ||
            width.toLong() * height > 64_000_000L ||
            options.outMimeType !in setOf("image/jpeg", "image/png", "image/webp")
        ) return null
        options.inJustDecodeBounds = false
        options.inSampleSize = 1
        while (maxOf(width, height) / options.inSampleSize > MAX_EDGE * 2) {
            options.inSampleSize *= 2
        }
        val image = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options) ?: return null
        try {
            for (edge in intArrayOf(MAX_EDGE, 480, 320)) {
                val longer = maxOf(edge, image.width, image.height)
                val scaled = Bitmap.createScaledBitmap(
                    image,
                    maxOf(1, image.width * edge / longer),
                    maxOf(1, image.height * edge / longer),
                    true,
                )
                try {
                    val buffer = ByteArrayOutputStream()
                    if (scaled.compress(Bitmap.CompressFormat.JPEG, 82, buffer) &&
                        buffer.size() <= MAX_THUMB
                    ) return buffer.toByteArray()
                } finally {
                    if (scaled !== image) scaled.recycle()
                }
            }
            return null
        } finally {
            image.recycle()
        }
    }

    private fun entries(): Array<File> =
        folder.listFiles() ?: throw IOException("Cannot list offline cache")

    private fun remove(file: File) {
        if (!file.delete() && file.exists()) throw IOException("Cannot remove cache item")
    }

    // Account for the temporary file as well as the old version during replacement.
    private fun prune(now: Long, incoming: Int) {
        val remaining = entries().filter { file ->
            val keep = validName.matches(file.name) &&
                now - file.lastModified() in 0L until MAX_AGE &&
                file.length() in OVERHEAD.toLong()..(ITEM_LIMIT + OVERHEAD).toLong()
            if (!keep) remove(file)
            keep
        }
        var total = remaining.sumOf { it.length() } + incoming
        if (total <= CAPACITY) return
        for (file in remaining.sortedBy { it.lastModified() }) {
            total -= file.length()
            remove(file)
            if (total <= CAPACITY) break
        }
    }

    @TargetApi(Build.VERSION_CODES.M)
    private fun key(): SecretKey {
        val vault = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (vault.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        val spec = KeyGenParameterSpec.Builder(
            ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
        ).setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        generator.init(spec)
        return generator.generateKey()
    }

    private fun store(name: String, bytes: ByteArray) {
        if (!folder.isDirectory && !folder.mkdirs()) throw IOException("Cannot create offline cache")
        val now = System.currentTimeMillis()
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        val nonce = cipher.iv
        check(nonce.size == IV_BYTES)
        val header = ByteBuffer.allocate(HEADER).put(VERSION).putLong(now).put(nonce).array()
        cipher.updateAAD(name.toByteArray(Charsets.UTF_8))
        cipher.updateAAD(header)
        val encrypted = cipher.doFinal(bytes)
        check(encrypted.size == bytes.size + TAG_BYTES)
        prune(now, HEADER + encrypted.size)
        val temp = File(folder, ".pending")
        try {
            temp.outputStream().use {
                it.write(header)
                it.write(encrypted)
                it.fd.sync()
            }
            Os.rename(temp.path, File(folder, name).path)
        } finally {
            if (temp.exists()) remove(temp)
        }
    }

    private fun load(name: String): ByteArray? {
        if (!folder.exists()) return null
        val now = System.currentTimeMillis()
        prune(now, 0)
        val file = File(folder, name)
        if (!file.isFile) return null
        val bytes = file.readBytes()
        val header = ByteBuffer.wrap(bytes)
        if (header.get() != VERSION || now - header.getLong() !in 0L until MAX_AGE) {
            remove(file)
            return null
        }
        val nonce = ByteArray(IV_BYTES)
        header.get(nonce)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(TAG_BYTES * 8, nonce))
        cipher.updateAAD(name.toByteArray(Charsets.UTF_8))
        cipher.updateAAD(bytes, 0, HEADER)
        return try {
            cipher.doFinal(bytes, HEADER, bytes.size - HEADER)
        } catch (_: AEADBadTagException) {
            remove(file)
            null
        }
    }
}
