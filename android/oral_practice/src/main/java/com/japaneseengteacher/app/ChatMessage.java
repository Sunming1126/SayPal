package com.japaneseengteacher.app;

import org.json.JSONObject;

public class ChatMessage {

    public enum Side {
        LEFT,
        RIGHT
    }

    public final Side side;
    public final CharSequence text;
    final String pronunciationKey;
    JSONObject pronunciation;

    public ChatMessage(Side side, CharSequence text) {
        this(side, text, null);
    }

    ChatMessage(Side side, CharSequence text, String pronunciationKey) {
        this.side = side;
        this.text = text;
        this.pronunciationKey = pronunciationKey;
    }
}
