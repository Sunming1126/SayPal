package com.caoyuming.saypal

import android.content.Intent
import com.japaneseengteacher.app.TrainingSelectActivity
import com.japaneseengteacher.app.VideoPlayerActivity
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "saypal/oral_practice",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> {
                    startActivity(Intent(this, TrainingSelectActivity::class.java))
                    result.success(null)
                }
                "openLesson" -> {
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
                                .putExtra("tutoring_title", title)
                                .putExtra("chapter_id", chapterId)
                                .putExtra("unit_id", unitId)
                                .putExtra("topic_id", topicId)
                                .putExtra("difficulty", difficulty),
                        )
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
