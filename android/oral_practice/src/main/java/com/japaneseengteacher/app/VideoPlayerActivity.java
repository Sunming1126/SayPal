package com.japaneseengteacher.app;

import android.app.AlertDialog;
import android.content.Context;
import android.content.Intent;
import android.graphics.BitmapFactory;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.View;
import android.view.MenuItem;
import android.widget.ProgressBar;
import android.widget.ImageView;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.Nullable;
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
import java.io.InputStream;


public class VideoPlayerActivity extends AppCompatActivity {

    private static final long PREPARE_TIMEOUT_MS = 12000L;
    static final String TUTORING_TITLE = "tutoring_title";
    private static final String REPLAY_COURSE_VIDEO = "replay_course_video";
    static final String EXTRA_START_AFTER_VIDEO = "start_after_video";

    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private ExoPlayer player;
    private PlayerView playerView;
    private ImageView videoCover;
    private ProgressBar loading;
    private TextView errorText;
    private TextView btnQuality;
    private boolean playbackReady = false;
    private boolean catalogVideo;
    private boolean tutoring;
    private boolean tutoringVisible;
    private boolean resumeTutoringPlayback;
    private boolean tutoringVideoClosed;
    private long tutoringVideoOpenedAt;
    private boolean firstFrameLogged;
    private long bufferingAt;
    private boolean resolvingOrigin;
    private boolean triedOrigin;
    private String activeUrl = "";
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
        if (tryOrigin()) return;
        resolvingOrigin = false;
        showErrorAndFinish(tutoring ? "视频加载超时，可以跳过视频进入通话" : "视频加载超时，请稍后重试");
    };

    // A slow stream can keep returning tiny chunks without ever timing out.
    // Keep the current stream playing while resolving a same-quality backup.
    private final Runnable recoverStall = () -> {
        if (!isStalled()) return;
        long since = bufferingAt;
        Intent lesson = getIntent();
        TutoringVideoCatalog.findVideo(lesson.getStringExtra("chapter_id"),
                lesson.getStringExtra("topic_id")).thenAccept(video -> mainHandler.post(() -> {
            if (video != null && since == bufferingAt && isStalled()) tryOrigin();
        }));
    };

    private boolean isStalled() {
        return catalogVideo && !triedOrigin && !tutoringVideoClosed && !isFinishing() && !isDestroyed()
                && bufferingAt > 0 && player != null && player.getPlayWhenReady()
                && player.getPlaybackState() == Player.STATE_BUFFERING;
    }

    private void prepareCall() {
        if (!tutoring || tutoringPreparation != null || tutoringVideoClosed || isFinishing()) return;
        Intent lesson = getIntent();
        tutoringPreparation = new TutoringCallPreparation(
                MainActivity.getOrCreateClientId(this),
                lesson.getStringExtra("unit_id"),
                lesson.getStringExtra("topic_id"));
    }

    static Intent replayCourseVideo(Context context, String chapterId, String topicId) {
        return new Intent(context, VideoPlayerActivity.class)
                .putExtra(TUTORING_TITLE, "教学视频")
                .putExtra(REPLAY_COURSE_VIDEO, true)
                .putExtra("chapter_id", chapterId)
                .putExtra("topic_id", topicId);
    }

    @Override
    protected void onCreate(@Nullable Bundle savedInstanceState) {
        tutoringVideoOpenedAt = getIntent().getLongExtra("lesson_open_ms", SystemClock.elapsedRealtime());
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
        videoCover = findViewById(R.id.video_cover);
        showVideoCover(getIntent().getStringExtra("cover_asset"));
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

        if (catalogVideo) {
            if (!playHostedLesson(getIntent().getStringExtra("video_id"))) {
                loadTutoringVideo(0, true, true);
            }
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

    private boolean playHostedLesson(String videoId) {
        String preferred = TutoringVideoSource.preferred(videoId);
        if (preferred == null) return false;
        defaultUrl = preferred;
        JSONArray options = new JSONArray();
        for (boolean original : new boolean[] { false, true }) {
            String url = TutoringVideoSource.url(videoId, original);
            if (url == null) continue;
            java.util.Map<String, String> stream = new java.util.HashMap<>();
            stream.put("definition", original ? "OD" : "LD");
            stream.put("label", original ? "原画" : "流畅");
            stream.put("format", "mp4");
            stream.put("url", url);
            options.put(new JSONObject(stream));
        }
        tutoringVideoStreams = options.toString();
        parseStreams(tutoringVideoStreams);
        setupQualityButton();
        logVideoMilestone(TutoringVideoSource.hasOriginal(videoId) ? "source_original" : "source_single");
        startPlayback(defaultUrl);
        return true;
    }

    private boolean tryOrigin() {
        if (!catalogVideo || triedOrigin || !TutoringVideoSource.isHosted(activeUrl)
                || tutoringVideoClosed || isFinishing() || isDestroyed()) return false;
        long positionMs = player == null ? 0 : player.getCurrentPosition();
        boolean resume = player == null || player.getPlayWhenReady() || resumeTutoringPlayback;
        boolean original = currentStreamIndex >= 0 && currentStreamIndex < streams.size()
                && "OD".equalsIgnoreCase(streams.get(currentStreamIndex).definition);
        logVideoMilestone("origin_fallback");
        if (player != null) player.stop();
        loadTutoringVideo(positionMs, resume, original);
        return true;
    }

    private void loadTutoringVideo(long positionMs, boolean resume, boolean original) {
        triedOrigin = true;
        resolvingOrigin = true;
        playbackReady = false;
        loading.setVisibility(View.VISIBLE);
        btnQuality.setEnabled(false);
        mainHandler.removeCallbacks(prepareTimeoutRunnable);
        mainHandler.postDelayed(prepareTimeoutRunnable, PREPARE_TIMEOUT_MS);
        Intent lesson = getIntent();
        TutoringVideoCatalog.findVideo(lesson.getStringExtra("chapter_id"),
                lesson.getStringExtra("topic_id")).thenAccept(video -> mainHandler.post(() -> {
            if (!resolvingOrigin || tutoringVideoClosed || isFinishing() || isDestroyed()) return;
            resolvingOrigin = false;
            btnQuality.setEnabled(true);
            if (video == null) {
                showErrorAndFinish("暂时无法加载课程视频");
                return;
            }
            logVideoMilestone("source_ready");
            defaultUrl = video.optString("url");
            JSONArray renditions = video.optJSONArray("streams");
            tutoringVideoStreams = renditions == null ? null : renditions.toString();
            parseStreams(tutoringVideoStreams);
            for (StreamItem stream : streams) {
                if (original && "OD".equalsIgnoreCase(stream.definition)) {
                    defaultUrl = stream.url;
                    break;
                }
            }
            setupQualityButton();
            startPlayback(defaultUrl, positionMs, resume);
        }));
    }

    private void showVideoCover(String asset) {
        if (asset == null || !asset.matches("assets/images/tutoring/[a-z0-9.-]+")) return;
        android.content.res.AssetManager assets = getApplicationContext().getAssets();
        java.util.concurrent.CompletableFuture.runAsync(() -> {
            try (InputStream input = assets.open("flutter_assets/" + asset)) {
                android.graphics.Bitmap cover = BitmapFactory.decodeStream(input);
                if (cover == null) return;
                mainHandler.post(() -> {
                    if (firstFrameLogged || tutoringVideoClosed || isFinishing() || isDestroyed()) return;
                    videoCover.setImageBitmap(cover);
                    videoCover.setVisibility(View.VISIBLE);
                });
            } catch (IOException ignored) {
                // Older deep links can open the video without a local cover.
            }
        });
    }

    private void logVideoMilestone(String stage) {
        if (catalogVideo) {
            android.util.Log.i("TutoringVideoTiming", stage + " +"
                    + (SystemClock.elapsedRealtime() - tutoringVideoOpenedAt) + "ms");
        }
    }

    private void finishTutoringVideo() {
        if (isFinishing()) return;
        prepareCall();
        tutoringVideoClosed = true;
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
        if (target.url.equals(activeUrl)) {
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
        startPlayback(target.url, positionMs, player == null || player.getPlayWhenReady());
    }

    private void startPlayback(String url) {
        startPlayback(url, 0, true);
    }

    private void startPlayback(String url, long positionMs, boolean resume) {
        try {
            activeUrl = url;
            mainHandler.removeCallbacks(recoverStall);
            playbackReady = false;
            bufferingAt = 0;
            if (loading != null) loading.setVisibility(View.VISIBLE);
            if (errorText != null) errorText.setVisibility(View.GONE);

            boolean hosted = TutoringVideoSource.isHosted(url);
            boolean reused = false;
            if (player == null) {
                if (hosted && positionMs == 0) player = TutoringPlayerWarmup.take(url);
                reused = player != null;
                if (!reused) {
                    player = catalogVideo || hosted ? TutoringPlayerWarmup.newPlayer(this)
                            : new ExoPlayer.Builder(this).build();
                }
                playerView.setKeepContentOnPlayerReset(catalogVideo || hosted);
                playerView.setControllerAutoShow(false);
                playerView.setControllerShowTimeoutMs(3000);
                // Hide controls initially; user taps screen to show them
                playerView.hideController();

                player.addListener(new Player.Listener() {
                    @Override
                    public void onRenderedFirstFrame() {
                        videoCover.setVisibility(View.GONE);
                        if (!firstFrameLogged) {
                            firstFrameLogged = true;
                            logVideoMilestone("first_frame");
                            mainHandler.postDelayed(() -> {
                                if (tutoringVideoClosed || isFinishing() || isDestroyed()) return;
                                prepareCall();
                                if (catalogVideo && !triedOrigin) {
                                    TutoringVideoCatalog.prefetch(getIntent().getStringExtra("chapter_id"));
                                }
                            }, 1200);
                        }
                    }

                    @Override
                    public void onPlaybackStateChanged(int playbackState) {
                        if (playbackState == Player.STATE_READY) {
                            mainHandler.removeCallbacks(recoverStall);
                            if (bufferingAt > 0) {
                                logVideoMilestone("recovered_" + (SystemClock.elapsedRealtime() - bufferingAt) + "ms");
                                bufferingAt = 0;
                            }
                            if (!playbackReady) logVideoMilestone("ready");
                            playbackReady = true;
                            mainHandler.removeCallbacks(prepareTimeoutRunnable);
                            if (loading != null) loading.setVisibility(View.GONE);
                            return;
                        }
                        if (playbackState == Player.STATE_BUFFERING) {
                            if (playbackReady && bufferingAt == 0) {
                                bufferingAt = SystemClock.elapsedRealtime();
                                logVideoMilestone("rebuffer");
                                mainHandler.postDelayed(recoverStall, 1800);
                            }
                            if (loading != null) loading.setVisibility(View.VISIBLE);
                            return;
                        }
                        if (playbackState == Player.STATE_ENDED) {
                            logVideoMilestone("ended");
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
                        if (tryOrigin()) return;
                        showErrorAndFinish("视频播放失败");
                    }

                    @Override
                    public void onIsPlayingChanged(boolean isPlaying) {
                        if (isPlaying) logVideoMilestone("playing");
                    }

                    @Override
                    public void onPlayWhenReadyChanged(boolean playWhenReady, int reason) {
                        mainHandler.removeCallbacks(recoverStall);
                        if (playWhenReady && isStalled()) mainHandler.postDelayed(recoverStall, 1800);
                    }

                    @Override
                    public void onIsLoadingChanged(boolean isLoading) {
                        if (!resolvingOrigin && !playbackReady && loading != null) {
                            loading.setVisibility(isLoading ? View.VISIBLE : View.GONE);
                        }
                    }
                });
                playerView.setPlayer(player);
            }

            if (!reused) {
                MediaItem mediaItem = MediaItem.fromUri(Uri.parse(url));
                if (hosted) {
                    player.setMediaSource(TutoringVideoCache.media(this, null)
                            .createMediaSource(mediaItem), positionMs);
                } else {
                    player.setMediaItem(mediaItem, positionMs);
                }
            }
            player.setRepeatMode(Player.REPEAT_MODE_OFF);
            resumeTutoringPlayback = resume && !tutoringVisible;
            player.setPlayWhenReady(resume && tutoringVisible);
            if (!reused) player.prepare();
            mainHandler.removeCallbacks(prepareTimeoutRunnable);
            if (reused && player.getPlaybackState() == Player.STATE_READY) {
                playbackReady = true;
                loading.setVisibility(View.GONE);
                logVideoMilestone("ready");
            } else {
                mainHandler.postDelayed(prepareTimeoutRunnable, hosted && catalogVideo ? 8000L : PREPARE_TIMEOUT_MS);
            }
        } catch (Exception e) {
            if (tryOrigin()) return;
            android.util.Log.e("VideoPlayer", "startPlayback exception", e);
            showErrorAndFinish("视频播放异常: " + e.getMessage());
        }
    }

    @Override
    protected void onStart() {
        super.onStart();
        tutoringVisible = true;
        if (player != null && resumeTutoringPlayback) {
            resumeTutoringPlayback = false;
            player.play();
        }
    }

    @Override
    protected void onStop() {
        super.onStop();
        tutoringVisible = false;
        if (player != null) {
            resumeTutoringPlayback = player.getPlayWhenReady();
            player.pause();
        }
    }

    @Override
    protected void onDestroy() {
        android.util.Log.d("VideoPlayer", "onDestroy called");
        mainHandler.removeCallbacksAndMessages(null);
        tutoringVideoClosed = true;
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
