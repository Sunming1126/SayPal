package com.japaneseengteacher.app;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import androidx.media3.common.MediaItem;
import androidx.media3.datasource.DataSpec;
import androidx.media3.datasource.ResolvingDataSource;
import androidx.media3.exoplayer.DefaultLoadControl;
import androidx.media3.exoplayer.ExoPlayer;

import java.io.InterruptedIOException;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

/** One paused player for the first visible lesson. All ownership changes run on main. */
final class TutoringPlayerWarmup implements ResolvingDataSource.Resolver {
    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static String selected;
    private static TutoringPlayerWarmup pending;
    private final CountDownLatch activated = new CountDownLatch(1);
    private final ExoPlayer player;
    private final Runnable expiry = this::discard;
    private volatile boolean cancelled;

    static void select(String url) {
        if (pending != null && url != null && url.equals(selected)) return;
        if (pending != null) pending.discard();
        selected = url;
    }

    static void prefixReady(Context context, String url) {
        if (!url.equals(selected) || pending != null) return;
        try {
            pending = new TutoringPlayerWarmup(context.getApplicationContext());
            pending.player.setMediaSource(TutoringVideoCache.media(context, pending)
                    .createMediaSource(MediaItem.fromUri(url)));
            pending.player.prepare();
            MAIN.postDelayed(pending.expiry, 18000);
        } catch (RuntimeException unavailable) {
            if (pending != null) pending.discard();
        }
    }

    static ExoPlayer take(String url) {
        TutoringPlayerWarmup ready = pending;
        boolean matches = url.equals(selected);
        selected = null;
        if (ready == null) return null;
        if (!matches || ready.player.getPlayerError() != null) {
            ready.discard();
            return null;
        }
        pending = null;
        MAIN.removeCallbacks(ready.expiry);
        ready.activated.countDown();
        Log.i("TutoringVideoTiming", "player_reused");
        return ready.player;
    }

    static ExoPlayer newPlayer(Context context) {
        return new ExoPlayer.Builder(context.getApplicationContext())
                .setLoadControl(new DefaultLoadControl.Builder()
                        .setBufferDurationsMsForStreaming(20000, 45000, 700, 2500)
                        .setPrioritizeTimeOverSizeThresholdsForStreaming(true)
                        .build())
                .build();
    }

    private TutoringPlayerWarmup(Context context) {
        player = newPlayer(context);
    }

    // Called only by the upstream loader on a cache miss. Until the user taps
    // the lesson the decoder can consume the cached prefix, never more data.
    @Override
    public DataSpec resolveDataSpec(DataSpec dataSpec) throws InterruptedIOException {
        try {
            if (!activated.await(22, TimeUnit.SECONDS) || cancelled) {
                throw new InterruptedIOException("Lesson no longer visible");
            }
            return dataSpec;
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
            throw new InterruptedIOException("Lesson load interrupted");
        }
    }

    private void discard() {
        if (pending != this) return;
        pending = null;
        MAIN.removeCallbacks(expiry);
        cancelled = true;
        activated.countDown();
        player.release();
    }
}
