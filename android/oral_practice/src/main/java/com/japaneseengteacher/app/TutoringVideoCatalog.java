package com.japaneseengteacher.app;

import android.net.Uri;
import android.os.SystemClock;

import androidx.annotation.NonNull;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.IOException;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;

import okhttp3.Call;
import okhttp3.Callback;
import okhttp3.Request;
import okhttp3.Response;

/** Shares each chapter request between the course list and the video player. */
final class TutoringVideoCatalog {
    private static final long TTL_MS = TimeUnit.MINUTES.toMillis(3);
    private static final Map<String, Chapter> CHAPTERS = new HashMap<>();

    private static final class Chapter {
        final CompletableFuture<JSONArray> topics = new CompletableFuture<>();
        final long expiresAt = SystemClock.elapsedRealtime() + TTL_MS;
    }

    private TutoringVideoCatalog() {}

    static CompletableFuture<?> prefetch(String chapterId) {
        if (chapterId != null && chapterId.matches("chapter_0[1-3]")) {
            return load(chapterId, false).topics;
        }
        return CompletableFuture.completedFuture(null);
    }

    private static synchronized Chapter load(String chapterId, boolean refresh) {
        Chapter cached = CHAPTERS.get(chapterId);
        if (cached != null && (!cached.topics.isDone()
                || (!refresh && cached.expiresAt > SystemClock.elapsedRealtime()))) {
            return cached;
        }
        Chapter chapter = new Chapter();
        CHAPTERS.put(chapterId, chapter);
        request(chapterId, chapter, !refresh);
        return chapter;
    }

    private static void request(String chapterId, Chapter chapter, boolean useCache) {
        String encoded = Uri.encode(chapterId);
        String endpoint = useCache
                ? AIConfigHelper.TUTORING_METADATA_BASE_URL + "/" + encoded
                : AIConfigHelper.AGENT_API_BASE_URL + "/training/chapters/" + encoded + "/topics?limit=200";
        TutoringCallPreparation.CLIENT.newCall(new Request.Builder().url(endpoint).build())
                .enqueue(new Callback() {
                    @Override
                    public void onFailure(@NonNull Call call, @NonNull IOException error) {
                        finishRequest(chapterId, chapter, null, useCache);
                    }

                    @Override
                    public void onResponse(@NonNull Call call, @NonNull Response response) {
                        JSONArray topics = null;
                        try (Response result = response) {
                            if (result.isSuccessful() && result.body() != null) {
                                topics = new JSONObject(result.body().string()).getJSONArray("items");
                            }
                        } catch (Exception ignored) {
                            // Failures are evicted so reopening can retry.
                        }
                        finishRequest(chapterId, chapter, topics, useCache);
                    }
                });
    }

    private static void finishRequest(String id, Chapter chapter, JSONArray topics, boolean useCache) {
        if (topics == null && useCache) {
            request(id, chapter, false);
            return;
        }
        if (topics == null) {
            synchronized (TutoringVideoCatalog.class) {
                CHAPTERS.remove(id, chapter);
            }
        }
        chapter.topics.complete(topics);
    }

    static CompletableFuture<JSONObject> findVideo(String chapterId, String topicId) {
        if (chapterId == null || topicId == null) return CompletableFuture.completedFuture(null);
        return load(chapterId, false).topics.thenCompose(topics -> {
            JSONObject video = find(topics, topicId);
            if (video == null || isFresh(video)) return CompletableFuture.completedFuture(video);
            return load(chapterId, true).topics.thenApply(fresh -> {
                JSONObject replacement = find(fresh, topicId);
                return replacement != null && isFresh(replacement) ? replacement : null;
            });
        });
    }

    private static JSONObject find(JSONArray topics, String topicId) {
        if (topics == null) return null;
        for (int i = 0; i < topics.length(); i++) {
            JSONObject topic = topics.optJSONObject(i);
            if (topic != null && topicId.equals(topic.optString("topic_id"))) {
                return topic.optJSONObject("video");
            }
        }
        return null;
    }

    private static boolean isFresh(JSONObject video) {
        if (!isFreshUrl(video.optString("url"))) return false;
        JSONArray streams = video.optJSONArray("streams");
        if (streams == null) return true;
        for (int i = 0; i < streams.length(); i++) {
            JSONObject stream = streams.optJSONObject(i);
            if (stream != null && "OD".equalsIgnoreCase(stream.optString("definition"))) {
                return isFreshUrl(stream.optString("url"));
            }
        }
        return true;
    }

    private static boolean isFreshUrl(String url) {
        if (url.isEmpty()) return false;
        Uri uri = Uri.parse(url);
        if (!"https".equalsIgnoreCase(uri.getScheme()) || uri.getHost() == null) return false;
        String expires = uri.getQueryParameter("Expires");
        if (expires == null) return true;
        try {
            return Long.parseLong(expires) > System.currentTimeMillis() / 1000 + 30;
        } catch (NumberFormatException ignored) {
            return false;
        }
    }
}
