package com.caoyuming.saypal

import android.content.Context
import android.content.pm.ApplicationInfo
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

internal object DebugVoiceCredentials {
    private const val inboxName = "saypal.debug.voice-token"

    fun register(context: Context, messenger: BinaryMessenger) {
        if ((context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) == 0) return
        val inbox = File(context.filesDir, inboxName)
        MethodChannel(messenger, "saypal/debug_voice").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "read" -> result.success(
                        if (inbox.isFile && inbox.length() in 1L..4096L) inbox.readText() else null,
                    )
                    "clear" -> {
                        if (inbox.exists() && !inbox.delete()) {
                            result.error("clear_failed", "Unable to clear debug credential inbox.", null)
                        } else {
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (_: IOException) {
                result.error("inbox_unavailable", "Debug credential inbox unavailable.", null)
            }
        }
    }
}
