package com.caoyuming.saypal

import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Bundle
import com.japaneseengteacher.app.TrainingSelectActivity
import com.japaneseengteacher.app.TutoringNavigation
import com.japaneseengteacher.app.TutoringVideoWarmupService
import com.japaneseengteacher.app.VideoPlayerActivity
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var tutoringNavigation: MethodChannel? = null
    private var tutoringTab: Int? = null
    private var tutoringCallId: String? = null
    private var tutoringReturn: PendingIntent? = null
    private val tutoringVisibility = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.getStringExtra(TutoringNavigation.CALL_ID) == tutoringCallId) {
                clearTutoringReturn()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val filter = IntentFilter(TutoringNavigation.CALL_VISIBLE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(tutoringVisibility, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(tutoringVisibility, filter)
        }
        readTutoringNavigation(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        readTutoringNavigation(intent)
    }

    private fun readTutoringNavigation(intent: Intent) {
        val tab = intent.getIntExtra(TutoringNavigation.TAB, -1)
        if (tab !in 0..3) return
        @Suppress("DEPRECATION")
        val returnToCall = intent.getParcelableExtra<PendingIntent>(
            TutoringNavigation.RETURN_TO_CALL,
        )?.takeIf { it.creatorPackage == packageName }
        tutoringTab = tab
        tutoringCallId = intent.getStringExtra(TutoringNavigation.CALL_ID)
        tutoringReturn = returnToCall
        intent.removeExtra(TutoringNavigation.TAB)
        intent.removeExtra(TutoringNavigation.CALL_ID)
        intent.removeExtra(TutoringNavigation.RETURN_TO_CALL)
        tutoringNavigation?.invokeMethod("navigationChanged", null)
    }

    private fun clearTutoringReturn() {
        tutoringCallId = null
        tutoringReturn = null
        tutoringNavigation?.invokeMethod("navigationChanged", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        DebugVoiceCredentials.register(this, flutterEngine.dartExecutor.binaryMessenger)
        GuestVoiceIdentity.register(flutterEngine.dartExecutor.binaryMessenger)
        tutoringNavigation = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "saypal/tutoring_navigation",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "navigationState" -> {
                        val state = mapOf(
                            "tab" to tutoringTab,
                            "hasPausedCall" to (tutoringReturn != null),
                        )
                        tutoringTab = null
                        result.success(state)
                    }
                    "resumeCall" -> {
                        val callId = tutoringCallId
                        val opened = try {
                            if (tutoringReturn != null && callId != null) {
                                startActivity(
                                    Intent(TutoringNavigation.RETURN_TO_CALL)
                                        .setClassName(
                                            packageName,
                                            "com.japaneseengteacher.app.MainActivity",
                                        )
                                        .putExtra(TutoringNavigation.CALL_ID, callId)
                                        .addFlags(
                                            Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                                                Intent.FLAG_ACTIVITY_SINGLE_TOP,
                                        ),
                                )
                                true
                            } else {
                                false
                            }
                        } catch (_: ActivityNotFoundException) {
                            false
                        }
                        clearTutoringReturn()
                        result.success(opened)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "saypal/oral_practice",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> {
                    startActivity(Intent(this, TrainingSelectActivity::class.java))
                    result.success(null)
                }
                "prefetchLessonVideos" -> {
                    val ids = call.argument<List<String>>("videoIds").orEmpty().take(2)
                    try {
                        startService(Intent(this, TutoringVideoWarmupService::class.java)
                            .putExtra(TutoringVideoWarmupService.VIDEO_IDS, ids.toTypedArray()))
                    } catch (_: IllegalStateException) {
                        // Android can defer background work if the app just lost focus.
                    }
                    result.success(null)
                }
                "openLesson" -> {
                    if (tutoringReturn != null) {
                        result.error("tutoring_call_active", "A tutoring call is still open", null)
                        return@setMethodCallHandler
                    }
                    val title = call.argument<String>("title")
                    val chapterId = call.argument<String>("chapterId")
                    val unitId = call.argument<String>("unitId")
                    val topicId = call.argument<String>("topicId")
                    val difficulty = call.argument<Int>("difficulty")
                    if (title.isNullOrBlank() || chapterId.isNullOrBlank() ||
                        unitId.isNullOrBlank() || topicId.isNullOrBlank() ||
                        difficulty == null || difficulty !in 1..3
                    ) {
                        result.error("invalid_lesson", "Missing course information", null)
                    } else {
                        startActivity(
                            Intent(this, VideoPlayerActivity::class.java)
                                .putExtra("lesson_open_ms", android.os.SystemClock.elapsedRealtime())
                                .putExtra("video_id", call.argument<String>("videoId"))
                                .putExtra("tutoring_title", title)
                                .putExtra("chapter_id", chapterId)
                                .putExtra("unit_id", unitId)
                                .putExtra("topic_id", topicId)
                                .putExtra("cover_asset", call.argument<String>("coverAsset"))
                                .putExtra("difficulty", difficulty),
                        )
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        unregisterReceiver(tutoringVisibility)
        tutoringNavigation?.setMethodCallHandler(null)
        super.onDestroy()
    }
}
