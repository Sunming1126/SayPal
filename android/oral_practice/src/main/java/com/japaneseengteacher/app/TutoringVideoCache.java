package com.japaneseengteacher.app;

import android.content.Context;
import android.util.Log;

import androidx.media3.database.StandaloneDatabaseProvider;
import androidx.media3.datasource.DataSource;
import androidx.media3.datasource.DataSpec;
import androidx.media3.datasource.DefaultHttpDataSource;
import androidx.media3.datasource.ResolvingDataSource;
import androidx.media3.datasource.cache.CacheDataSource;
import androidx.media3.datasource.cache.CacheWriter;
import androidx.media3.datasource.cache.LeastRecentlyUsedCacheEvictor;
import androidx.media3.datasource.cache.SimpleCache;
import androidx.media3.exoplayer.source.ProgressiveMediaSource;

import java.io.File;

/** Process-wide cache shared by the warmup service and the player in :oral_practice. */
final class TutoringVideoCache {
    private static final long CAPACITY = 128L * 1024 * 1024;
    private static SimpleCache cache;

    private TutoringVideoCache() {}

    private static synchronized SimpleCache cache(Context context) {
        if (cache == null) {
            Context app = context.getApplicationContext();
            cache = new SimpleCache(new File(app.getCacheDir(), "tutoring-media"),
                    new LeastRecentlyUsedCacheEvictor(CAPACITY), new StandaloneDatabaseProvider(app));
        }
        return cache;
    }

    private static DefaultHttpDataSource.Factory network() {
        return new DefaultHttpDataSource.Factory()
                .setConnectTimeoutMs(4000)
                .setReadTimeoutMs(6000);
    }

    private static CacheDataSource.Factory cached(Context context, DataSource.Factory upstream) {
        return new CacheDataSource.Factory().setCache(cache(context))
                .setUpstreamDataSourceFactory(upstream)
                // A tap during prefetch can reuse the in-flight range instead of downloading it twice.
                .setFlags(CacheDataSource.FLAG_IGNORE_CACHE_ON_ERROR | CacheDataSource.FLAG_BLOCK_ON_CACHE);
    }

    static CacheWriter prefixWriter(Context context, String url, boolean metered) {
        long bytes = (metered ? 1536L : 2048L) * 1024;
        DataSpec prefix = new DataSpec.Builder().setUri(url).setLength(bytes).build();
        return new CacheWriter(cached(context, network()).createDataSource(), prefix, null, null);
    }

    static ProgressiveMediaSource.Factory media(Context context, ResolvingDataSource.Resolver gate) {
        Context app = context.getApplicationContext();
        DataSource.Factory upstream = gate == null ? network()
                : new ResolvingDataSource.Factory(network(), gate);
        // The loader thread opens the database. Never wait for its index on the UI thread.
        DataSource.Factory source = () -> {
            try {
                return cached(app, upstream).createDataSource();
            } catch (RuntimeException unavailable) {
                Log.w("TutoringVideoTiming", "cache_unavailable");
                return upstream.createDataSource();
            }
        };
        return new ProgressiveMediaSource.Factory(source).setContinueLoadingCheckIntervalBytes(128 * 1024);
    }
}
