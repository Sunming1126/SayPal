package com.japaneseengteacher.app;

import android.app.Service;
import android.content.Intent;
import android.os.IBinder;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CompletableFuture;

/** Runs metadata prefetch in the same Android process as the video player. */
public final class TutoringVideoWarmupService extends Service {
    public static final String CHAPTERS = "tutoring_video_chapters";

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        List<CompletableFuture<?>> tasks = new ArrayList<>();
        String[] chapters = intent == null ? null : intent.getStringArrayExtra(CHAPTERS);
        if (chapters != null) {
            for (String chapter : chapters) tasks.add(TutoringVideoCatalog.prefetch(chapter));
        }
        CompletableFuture.allOf(tasks.toArray(new CompletableFuture<?>[0]))
                .whenComplete((unused, error) -> stopSelf(startId));
        return START_NOT_STICKY;
    }
}
