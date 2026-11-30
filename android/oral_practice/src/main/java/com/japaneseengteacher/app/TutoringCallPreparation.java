package com.japaneseengteacher.app;

import android.net.Uri;
import android.os.Handler;
import android.os.Looper;

import androidx.annotation.NonNull;

import org.json.JSONObject;

import java.io.IOException;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.TimeUnit;

import okhttp3.Call;
import okhttp3.Callback;
import okhttp3.MediaType;
import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.RequestBody;
import okhttp3.Response;

final class TutoringCallPreparation {
    static final String EXTRA_HANDOFF_ID = "tutoring_call_preparation";
    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static final ConcurrentHashMap<String, TutoringCallPreparation> HANDOFFS =
            new ConcurrentHashMap<>();
    static final OkHttpClient CLIENT = new OkHttpClient.Builder()
            .callTimeout(10, TimeUnit.SECONDS)
            .build();

    final CompletableFuture<JSONObject> guest = new CompletableFuture<>();
    final CompletableFuture<JSONObject> topic = new CompletableFuture<>();
    private final Call guestCall;
    private final Call courseCall;
    private boolean handedOff;

    TutoringCallPreparation(String clientId, String unitId, String topicId) {
        String base = AIConfigHelper.AGENT_API_BASE_URL;
        JSONObject payload = new JSONObject(java.util.Collections.singletonMap("client_id", clientId));
        RequestBody body = RequestBody.create(
                payload.toString(), MediaType.parse("application/json; charset=utf-8"));
        guestCall = CLIENT.newCall(new Request.Builder().url(base + "/guest/bootstrap").post(body).build());
        courseCall = CLIENT.newCall(new Request.Builder()
                .url(base + "/training/units/" + Uri.encode(unitId)).build());
        enqueue(guestCall, guest, null);
        enqueue(courseCall, topic, topicId);
    }

    private static void enqueue(Call call, CompletableFuture<JSONObject> future, String topicId) {
        call.enqueue(new Callback() {
            @Override
            public void onFailure(@NonNull Call call, @NonNull IOException error) {
                future.complete(null);
            }

            @Override
            public void onResponse(@NonNull Call call, @NonNull Response response) {
                JSONObject result = null;
                try (Response source = response) {
                    if (source.isSuccessful() && source.body() != null) {
                        JSONObject payload = new JSONObject(source.body().string());
                        result = topicId == null ? payload : MainActivity.findTopicInUnitJson(payload, topicId);
                    }
                } catch (Exception ignored) {
                    // The call screen can retry through its normal endpoints.
                }
                future.complete(result);
            }
        });
    }

    String handOff() {
        String id = UUID.randomUUID().toString();
        handedOff = true;
        HANDOFFS.put(id, this);
        MAIN.postDelayed(() -> {
            TutoringCallPreparation unclaimed = HANDOFFS.remove(id);
            if (unclaimed != null) unclaimed.cancel();
        }, TimeUnit.SECONDS.toMillis(20));
        return id;
    }

    static TutoringCallPreparation take(String id) {
        return id == null ? null : HANDOFFS.remove(id);
    }

    void cancelUnlessHandedOff() {
        if (!handedOff) cancel();
    }

    void cancel() {
        guestCall.cancel();
        courseCall.cancel();
    }
}
