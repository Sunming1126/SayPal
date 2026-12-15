package com.caoyuming.saypal

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.security.KeyPair
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.Signature
import java.security.spec.ECGenParameterSpec

/** An installation-scoped signing key. Only its public key and signatures leave Android. */
internal object GuestVoiceIdentity {
    private const val KEYSTORE = "AndroidKeyStore"
    private const val ALIAS = "saypal.guest-voice.p256.v1"
    private val challengeFormat = Regex("[0-9a-zA-Z_-]{43}")

    fun register(messenger: BinaryMessenger) {
        // Flutter's default background task queue is serial and owned by the engine.
        MethodChannel(
            messenger,
            "saypal/guest_voice_identity",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler { call, result ->
            val challenge = when (call.method) {
                "publicKey" -> {
                    if (call.arguments != null) {
                        result.error("invalid_arguments", "publicKey takes no arguments.", null)
                        return@setMethodCallHandler
                    }
                    null
                }
                "sign" -> {
                    val value = (call.arguments as? Map<*, *>)?.get("challenge") as? String
                    if (value == null || !challengeFormat.matches(value)) {
                        result.error("invalid_challenge", "Invalid voice challenge.", null)
                        return@setMethodCallHandler
                    }
                    value
                }
                else -> {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
            }
            val encoded = try {
                val pair = loadOrCreateKey()
                val bytes = if (challenge == null) {
                    pair.public.encoded // DER SubjectPublicKeyInfo
                } else {
                    Signature.getInstance("SHA256withECDSA").run {
                        initSign(pair.private)
                        update("saypal-voice-v1\n$challenge".toByteArray(Charsets.UTF_8))
                        sign() // DER sequence of r and s
                    }
                }
                Base64.encodeToString(bytes, Base64.NO_WRAP)
            } catch (_: Exception) {
                result.error("identity_unavailable", "Voice signing key unavailable.", null)
                return@setMethodCallHandler
            }
            result.success(encoded)
        }
    }

    // A second Flutter engine may be started while the first is being detached.
    @Synchronized
    private fun loadOrCreateKey(): KeyPair {
        val store = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        val entry = store.getEntry(ALIAS, null)
        if (entry is KeyStore.PrivateKeyEntry) {
            return KeyPair(entry.certificate.publicKey, entry.privateKey)
        }
        // Never replace an existing key merely because a provider can't read it.
        check(!store.containsAlias(ALIAS))
        val spec = KeyGenParameterSpec.Builder(
            ALIAS,
            KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY,
        )
            .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
            .setDigests(KeyProperties.DIGEST_SHA256)
            .build()
        return KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, KEYSTORE).run {
            initialize(spec)
            generateKeyPair()
        }
    }
}
