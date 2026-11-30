package com.japaneseengteacher.app;

import android.app.AlertDialog;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.View;
import android.view.MenuItem;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.Nullable;
import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;

import androidx.media3.common.MediaItem;
import androidx.media3.common.PlaybackException;
import androidx.media3.common.Player;
import androidx.media3.exoplayer.ExoPlayer;
import androidx.media3.ui.PlayerView;

import com.google.android.material.appbar.MaterialToolbar;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;
import java.io.IOException;

import okhttp3.Call;
import okhttp3.Callback;
import okhttp3.Request;
import okhttp3.Response;

public class VideoPlayerActivity extends AppCompatActivity {

    private static final long PREPARE_TIMEOUT_MS = 12000L;
    private static final String TUTORING_TITLE = "tutoring_title";
    private static final String REPLAY_COURSE_VIDEO = "replay_course_video";
    static final String EXTRA_START_AFTER_VIDEO = "start_after_video";

    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private ExoPlayer player;
    private PlayerView playerView;
    private ProgressBar loading;
    private TextView errorText;
    private TextView btnQuality;
    private boolean playbackReady = false;
    private boolean catalogVideo;
    private boolean tutoring;
    private boolean tutoringVisible;
    private boolean resumeTutoringPlayback;
    private Call tutoringVideoCall;
    private TutoringCallPreparation tutoringPreparation;
    private String tutoringVideoStreams;

    /** Parsed stream list from video_streams JSON. */
    private static class StreamItem {
        final String definition;
        final String label;
        final String format;
        final String url;
        StreamItem(String definition, String label, String format, String url) {
            this.definition = definition;
            this.label = label;
            this.format = format;
            this.url = url;
        }
    }

    private final List<StreamItem> streams = new ArrayList<>();
    private int currentStreamIndex = -1;  // index into streams, -1 = original url
    private String defaultUrl = "";

    private final Runnable prepareTimeoutRunnable = () -> {
        if (playbackReady || isFinishing()) {
            return;
        }
        showErrorAndFinish(tutoring ? "视频加载超时，可以跳过视频进入通话" : "视频加载超时，请稍后重试");
    };

    static Intent replayCourseVideo(Context context, String chapterId, String topicId) {
        return new Intent(context, VideoPlayerActivity.class)
                .putExtra(TUTORING_TITLE, "教学视频")
                .putExtra(REPLAY_COURSE_VIDEO, true)
                .putExtra("chapter_id", chapterId)
                .putExtra("topic_id", topicId);
    }

    @Override
    protected void onCreate(@Nullable Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_video_player);
        View root = findViewById(R.id.video_player_root);
        ViewCompat.setOnApplyWindowInsetsListener(root, (view, windowInsets) -> {
            Insets safe = windowInsets.getInsets(
                    WindowInsetsCompat.Type.systemBars() | WindowInsetsCompat.Type.displayCutout());
            view.setPadding(safe.left, safe.top, safe.right, safe.bottom);
            return windowInsets;
        });
        WindowCompat.getInsetsController(getWindow(), root).setAppearanceLightStatusBars(false);
        ViewCompat.requestApplyInsets(root);

        String url = null;
        String streamsJson = null;
        try {
            Intent it = getIntent();
            if (it != null) {
                url = it.getStringExtra("video_url");
                streamsJson = it.getStringExtra("video_streams");
            }
        } catch (Exception ignored) {
        }
        if (url == null) url = "";
        url = url.trim();
        defaultUrl = url;
        catalogVideo = getIntent().hasExtra(TUTORING_TITLE);
        tutoring = catalogVideo && !getIntent().getBooleanExtra(REPLAY_COURSE_VIDEO, false);

        playerView = findViewById(R.id.player_view);
        MaterialToolbar toolbar = findViewById(R.id.toolbar);
        loading = findViewById(R.id.loading);
        errorText = findViewById(R.id.error_text);
        btnQuality = findViewById(R.id.btn_quality);

        if (toolbar != null) {
            toolbar.setTitle(catalogVideo ? getIntent().getStringExtra(TUTORING_TITLE) : "视频预览");
            toolbar.setNavigationIcon(androidx.appcompat.R.drawable.abc_ic_ab_back_material);
            toolbar.setNavigationOnClickListener(v -> {
                setResult(RESULT_OK);
                finish();
            });
            if (tutoring) {
                MenuItem skip = toolbar.getMenu().add("跳过视频");
                skip.setShowAsAction(MenuItem.SHOW_AS_ACTION_ALWAYS);
                skip.setOnMenuItemClickListener(item -> {
                    finishTutoringVideo();
                    return true;
                });
            }
        }

        if (playerView == null) {
            Toast.makeText(this, "播放器初始化失败", Toast.LENGTH_SHORT).show();
            setResult(RESULT_CANCELED);
            finish();
            return;
        }

        if (tutoring) {
            Intent lesson = getIntent();
            tutoringPreparation = new TutoringCallPreparation(
                    MainActivity.getOrCreateClientId(this),
                    lesson.getStringExtra("unit_id"),
                    lesson.getStringExtra("topic_id"));
        }
        if (catalogVideo) {
            loadTutoringVideo();
            return;
        }

        // Parse streams JSON
        parseStreams(streamsJson);

        // Setup quality button
        setupQualityButton();

        if (url.isEmpty() && streams.isEmpty()) {
            if (errorText != null) {
                errorText.setText("video_url 为空");
                errorText.setVisibility(View.VISIBLE);
            }
            setResult(RESULT_CANCELED);
            finish();
            return;
        }

        // Start playback with default or best available URL
        String playUrl = url.isEmpty() ? (streams.isEmpty() ? "" : streams.get(0).url) : url;
        if (playUrl.isEmpty()) {
            if (errorText != null) {
                errorText.setText("无可播放的视频地址");
                errorText.setVisibility(View.VISIBLE);
            }
            setResult(RESULT_CANCELED);
            finish();
            return;
        }
        startPlayback(playUrl);
    }

    private void loadTutoringVideo() {
        Intent lesson = getIntent();
        String chapterId = lesson.getStringExtra("chapter_id");
        String topicId = lesson.getStringExtra("topic_id");
        String endpoint = AIConfigHelper.AGENT_API_BASE_URL + "/training/chapters/"
                + Uri.encode(chapterId) + "/topics?limit=200";
        Request request = new Request.Builder().url(endpoint).build();
        tutoringVideoCall = TutoringCallPreparation.CLIENT.newCall(request);
        tutoringVideoCall.enqueue(new Callback() {
            @Override
            public void onFailure(@NonNull Call call, @NonNull IOException error) {
                reportTutoringVideoError(call);
            }

            @Override
            public void onResponse(@NonNull Call call, @NonNull Response response) {
                try (Response result = response) {
                    if (result.isSuccessful() && result.body() != null) {
                        JSONArray topics = new JSONObject(result.body().string()).getJSONArray("items");
                        for (int i = 0; i < topics.length(); i++) {
                            JSONObject topic = topics.optJSONObject(i);
                            if (topic == null || !topic.optString("topic_id").equals(topicId)) continue;
                            JSONObject video = topic.optJSONObject("video");
                            if (video == null || video.optString("url").isEmpty()) break;
                            String url = video.getString("url");
                            JSONArray renditions = video.optJSONArray("streams");
                            mainHandler.post(() -> {
                                if (!isCurrentTutoringRequest(call)) return;
                                defaultUrl = url;
                                tutoringVideoStreams = renditions == null ? null : renditions.toString();
                                parseStreams(tutoringVideoStreams);
                                for (StreamItem stream : streams) {
                                    if ("OD".equalsIgnoreCase(stream.definition)) {
                                        defaultUrl = stream.url;
                                        break;
                                    }
                                }
                                setupQualityButton();
                                startPlayback(defaultUrl);
                            });
                            return;
                        }
                    }
                } catch (Exception ignored) {
                    // The student can continue to the call while the video is unavailable.
                }
                reportTutoringVideoError(call);
            }
        });
    }

    private boolean isCurrentTutoringRequest(Call call) {
        return call == tutoringVideoCall && !call.isCanceled() && !isFinishing() && !isDestroyed();
    }

    private void reportTutoringVideoError(Call call) {
        mainHandler.post(() -> {
            if (isCurrentTutoringRequest(call)) {
                showErrorAndFinish(tutoring ? "视频暂时无法加载，可以跳过视频进入通话" : "视频暂时无法加载，请返回后重试");
            }
        });
    }

    private void finishTutoringVideo() {
        if (isFinishing()) return;
        if (tutoringVideoCall != null) tutoringVideoCall.cancel();
        mainHandler.removeCallbacks(prepareTimeoutRunnable);
        releasePlayer();
        Intent conversation = new Intent(this, MainActivity.class)
                .putExtras(getIntent())
                .putExtra("mode", "chapter")
                .putExtra(EXTRA_START_AFTER_VIDEO, true)
                .putExtra("tutoring_continue_ms", SystemClock.elapsedRealtime())
                .putExtra("topic_video_url", defaultUrl)
                .putExtra("topic_video_streams", tutoringVideoStreams);
        if (tutoringPreparation != null) {
            conversation.putExtra(TutoringCallPreparation.EXTRA_HANDOFF_ID, tutoringPreparation.handOff());
        }
        startActivity(conversation);
        finish();
    }

    private void parseStreams(String streamsJson) {
        streams.clear();
        if (streamsJson == null || streamsJson.trim().isEmpty()) return;
        try {
            JSONArray arr = new JSONArray(streamsJson);
            for (int i = 0; i < arr.length(); i++) {
                JSONObject obj = arr.optJSONObject(i);
                if (obj == null) continue;
                String definition = obj.optString("definition", "");
                String label = obj.optString("label", definition);
                String format = obj.optString("format", "");
                String sUrl = obj.optString("url", "");
                if (sUrl.isEmpty()) continue;
                streams.add(new StreamItem(definition, label, format, sUrl));
            }
        } catch (Exception ignored) {
        }
    }

    private void setupQualityButton() {
        if (btnQuality == null) return;
        if (streams.size() <= 1) {
            // No quality choice needed
            btnQuality.setVisibility(View.GONE);
            return;
        }
        btnQuality.setVisibility(View.VISIBLE);
        // Find which stream matches the default URL
        currentStreamIndex = -1;
        for (int i = 0; i < streams.size(); i++) {
            if (streams.get(i).url.equals(defaultUrl)) {
                currentStreamIndex = i;
                break;
            }
        }
        updateQualityLabel();
        btnQuality.setOnClickListener(v -> showQualityDialog());
    }

    private void updateQualityLabel() {
        if (btnQuality == null) return;
        if (streams.size() > 1) {
            btnQuality.setText("清晰度");
        } else if (currentStreamIndex >= 0 && currentStreamIndex < streams.size()) {
            btnQuality.setText(streams.get(currentStreamIndex).label);
        } else {
            btnQuality.setText("默认");
        }
    }

    private void showQualityDialog() {
        if (streams.isEmpty()) return;
        String[] labels = new String[streams.size()];
        for (int i = 0; i < streams.size(); i++) {
            labels[i] = streams.get(i).label;
        }
        int checked = currentStreamIndex >= 0 ? currentStreamIndex : 0;
        new AlertDialog.Builder(this)
                .setTitle("选择清晰度")
                .setSingleChoiceItems(labels, checked, (dialog, which) -> {
                    dialog.dismiss();
                    if (which != currentStreamIndex) {
                        switchStream(which);
                    }
                })
                .setNegativeButton("取消", null)
                .show();
    }

    private void switchStream(int newIndex) {
        if (newIndex < 0 || newIndex >= streams.size()) return;
        StreamItem target = streams.get(newIndex);
        if (target.url.equals(getCurrentUrl())) {
            currentStreamIndex = newIndex;
            updateQualityLabel();
            return;
        }
        // Save current position for seamless switch
        long positionMs = 0;
        if (player != null) {
            positionMs = player.getCurrentPosition();
        }
        currentStreamIndex = newIndex;
        updateQualityLabel();
        startPlayback(target.url, positionMs);
    }

    private String getCurrentUrl() {
        if (player == null) return "";
        MediaItem item = player.getCurrentMediaItem();
        if (item == null || item.requestMetadata == null || item.requestMetadata.mediaUri == null) return "";
        return item.requestMetadata.mediaUri.toString();
    }

    private void startPlayback(String url) {
        startPlayback(url, 0);
    }

    private void startPlayback(String url, long positionMs) {
        try {
            if (loading != null) loading.setVisibility(View.VISIBLE);
            if (errorText != null) errorText.setVisibility(View.GONE);

            if (player == null) {
                player = new ExoPlayer.Builder(this).build();
                playerView.setPlayer(player);
                playerView.setControllerAutoShow(false);
                playerView.setControllerShowTimeoutMs(3000);
                // Hide controls initially; user taps screen to show them
                playerView.hideController();

                player.addListener(new Player.Listener() {
                    @Override
                    public void onPlaybackStateChanged(int playbackState) {
                        if (playbackState == Player.STATE_READY) {
                            playbackReady = true;
                            mainHandler.removeCallbacks(prepareTimeoutRunnable);
                            if (loading != null) loading.setVisibility(View.GONE);
                            return;
                        }
                        if (playbackState == Player.STATE_BUFFERING) {
                            if (loading != null) loading.setVisibility(View.VISIBLE);
                            return;
                        }
                        if (playbackState == Player.STATE_ENDED) {
                            if (tutoring) {
                                finishTutoringVideo();
                            } else {
                                setResult(RESULT_OK);
                                finish();
                            }
                        }
                    }

                    @Override
                    public void onPlayerError(PlaybackException error) {
                        showErrorAndFinish("视频播放失败");
                    }

                    @Override
                    public void onIsLoadingChanged(boolean isLoading) {
                        if (!playbackReady && loading != null) {
                            loading.setVisibility(isLoading ? View.VISIBLE : View.GONE);
                        }
                    }
                });
            }

            MediaItem mediaItem = new MediaItem.Builder()
                    .setUri(Uri.parse(url))
                    .build();
            player.setMediaItem(mediaItem);
            if (positionMs > 0) {
                player.setMediaItem(mediaItem, positionMs);
            } else {
                player.setMediaItem(mediaItem);
            }
            player.setRepeatMode(Player.REPEAT_MODE_OFF);
            resumeTutoringPlayback = tutoring && !tutoringVisible;
            player.setPlayWhenReady(!tutoring || tutoringVisible);
            player.prepare();

            playbackReady = false;
            mainHandler.removeCallbacks(prepareTimeoutRunnable);
            mainHandler.postDelayed(prepareTimeoutRunnable, PREPARE_TIMEOUT_MS);
        } catch (Exception e) {
            android.util.Log.e("VideoPlayer", "startPlayback exception", e);
            showErrorAndFinish("视频播放异常: " + e.getMessage());
        }
    }

    @Override
    protected void onStart() {
        super.onStart();
        tutoringVisible = true;
        if (tutoring && player != null && resumeTutoringPlayback) {
            resumeTutoringPlayback = false;
            player.play();
        }
    }

    @Override
    protected void onStop() {
        super.onStop();
        tutoringVisible = false;
        if (player != null) {
            resumeTutoringPlayback = tutoring && player.getPlayWhenReady();
            player.pause();
        }
    }

    @Override
    protected void onDestroy() {
        android.util.Log.d("VideoPlayer", "onDestroy called");
        mainHandler.removeCallbacks(prepareTimeoutRunnable);
        if (tutoringVideoCall != null) tutoringVideoCall.cancel();
        if (tutoringPreparation != null) tutoringPreparation.cancelUnlessHandedOff();
        releasePlayer();
        super.onDestroy();
    }

    private void showErrorAndFinish(String message) {
        android.util.Log.d("VideoPlayer", "showErrorAndFinish: " + message);
        playbackReady = false;
        mainHandler.removeCallbacks(prepareTimeoutRunnable);
        try {
            if (loading != null) loading.setVisibility(View.GONE);
        } catch (Exception ignored) {
        }
        if (errorText != null) {
            errorText.setText(message);
            errorText.setVisibility(View.VISIBLE);
        } else {
            Toast.makeText(this, message, Toast.LENGTH_SHORT).show();
        }
        releasePlayer();
        if (!catalogVideo) {
            setResult(RESULT_CANCELED);
            finish();
        }
    }

    private void releasePlayer() {
        if (player == null) {
            return;
        }
        android.util.Log.d("VideoPlayer", "releasePlayer called");
        try {
            player.release();
        } catch (Exception ignored) {
        }
        player = null;
    }
}
