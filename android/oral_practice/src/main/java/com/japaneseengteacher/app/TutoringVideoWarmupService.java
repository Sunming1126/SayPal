package com.japaneseengteacher.app;

import android.app.Service;
import android.content.Intent;
import android.net.ConnectivityManager;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.util.Log;

import androidx.media3.datasource.cache.CacheWriter;

import java.io.IOException;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Only the visible lessons get a bounded prefix, never an entire chapter. */
public final class TutoringVideoWarmupService extends Service {
    public static final String VIDEO_IDS = "tutoring_video_ids";
    // All service callbacks run on the main thread. Limit speculative downloads
    // to four 1.5 MiB ranges per process on a metered connection.
    private static int remainingMeteredStarts = 4;
    private static final Set<String> meteredRequests = new HashSet<>();
    private final Handler main = new Handler(Looper.getMainLooper());
    private final ExecutorService workers = Executors.newFixedThreadPool(2);
    private final Map<String, Prefetch> active = new HashMap<>();

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String[] ids = intent == null ? null : intent.getStringArrayExtra(VIDEO_IDS);
        ConnectivityManager connection = getSystemService(ConnectivityManager.class);
        Set<String> visible = new LinkedHashSet<>();
        boolean metered = connection == null || connection.isActiveNetworkMetered();
        if (ids != null && connection != null && connection.getActiveNetwork() != null
                && (!metered || connection.getRestrictBackgroundStatus()
                == ConnectivityManager.RESTRICT_BACKGROUND_STATUS_DISABLED)) {
            for (String id : ids) {
                String url = TutoringVideoSource.preferred(id);
                if (url != null) visible.add(url);
                if (visible.size() == 2) break;
            }
        }
        TutoringPlayerWarmup.select(visible.isEmpty() ? null : visible.iterator().next());
        for (String url : new HashSet<>(active.keySet())) {
            if (!visible.contains(url)) active.remove(url).cancel();
        }
        for (String url : visible) {
            if (active.containsKey(url)) continue;
            if (metered && (remainingMeteredStarts == 0 || !meteredRequests.add(url))) continue;
            if (metered) remainingMeteredStarts--;
            Prefetch task = new Prefetch(url, metered);
            active.put(url, task);
            workers.execute(task);
        }
        if (active.isEmpty()) stopSelf(startId);
        return START_NOT_STICKY;
    }

    @Override
    public void onDestroy() {
        for (Prefetch task : active.values()) task.cancel();
        active.clear();
        workers.shutdownNow();
        super.onDestroy();
    }

    private final class Prefetch implements Runnable {
        private final String url;
        private final boolean metered;
        private volatile CacheWriter writer;
        private volatile boolean cancelled;

        Prefetch(String url, boolean metered) {
            this.url = url;
            this.metered = metered;
        }

        void cancel() {
            cancelled = true;
            if (writer != null) writer.cancel();
        }

        @Override
        public void run() {
            try {
                if (cancelled) return;
                writer = TutoringVideoCache.prefixWriter(getApplicationContext(), url, metered);
                if (cancelled) return;
                writer.cache();
                Log.i("TutoringVideoTiming", "prefix_ready");
                main.post(() -> {
                    if (!cancelled) TutoringPlayerWarmup.prefixReady(getApplicationContext(), url);
                });
            } catch (IOException | RuntimeException ignored) {
                // Foreground playback can still load the full URL or switch to the origin.
            } finally {
                main.post(() -> {
                    if (active.remove(url, this) && active.isEmpty()) stopSelf();
                });
            }
        }
    }
}
