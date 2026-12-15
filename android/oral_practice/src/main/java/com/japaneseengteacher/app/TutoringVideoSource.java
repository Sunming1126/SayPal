package com.japaneseengteacher.app;

/** The same versioned, fast-start MP4 assets used by the Flutter lesson player. */
final class TutoringVideoSource {
    private static final String BASE = "https://onesay.top/saypal/video-practice/v3/";

    private TutoringVideoSource() {}

    static boolean hasOriginal(String id) {
        return id != null && id.matches("lesson-(00[1-9]|0[1-9][0-9]|1[01][0-9]|120)");
    }

    static String url(String id, boolean original) {
        if (!hasOriginal(id) && (original ||
                !("teachers-office".equals(id) || "clever-rat".equals(id)))) return null;
        return BASE + (original ? "original/" : "") + id + ".mp4";
    }

    static String preferred(String id) {
        return url(id, hasOriginal(id));
    }

    static boolean isHosted(String url) {
        return url != null && url.startsWith(BASE);
    }
}
