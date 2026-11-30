package com.japaneseengteacher.app;

import com.ss.bytertc.engine.IAudioFrameObserver;
import com.ss.bytertc.engine.RTCEngine;
import com.ss.bytertc.engine.data.AudioChannel;
import com.ss.bytertc.engine.data.AudioFormat;
import com.ss.bytertc.engine.data.AudioFrameCallbackMethod;
import com.ss.bytertc.engine.data.AudioSampleRate;
import com.ss.bytertc.engine.data.StreamInfo;
import com.ss.bytertc.engine.utils.IAudioFrame;

import java.nio.ByteBuffer;
import java.util.concurrent.ArrayBlockingQueue;

/** Reads the same microphone audio that RTC publishes to the tutor. */
final class RtcPcmCapture implements IAudioFrameObserver {
    private static final AudioFrameCallbackMethod RECORD = AudioFrameCallbackMethod.AUDIO_FRAME_CALLBACK_RECORD;
    private final ArrayBlockingQueue<byte[]> frames = new ArrayBlockingQueue<>(100);
    private byte[] currentFrame = new byte[0];
    private int frameOffset;

    boolean start(RTCEngine engine) {
        if (engine.registerAudioFrameObserver(this) != 0) return false;
        if (engine.enableAudioFrameCallback(RECORD, new AudioFormat(
                AudioSampleRate.AUDIO_SAMPLE_RATE_16000, AudioChannel.AUDIO_CHANNEL_MONO)) == 0) {
            return true;
        }
        engine.registerAudioFrameObserver(null);
        return false;
    }

    void stop(RTCEngine engine) {
        engine.disableAudioFrameCallback(RECORD);
        engine.registerAudioFrameObserver(null);
        frames.clear();
    }

    void read(byte[] chunk) throws InterruptedException {
        int offset = 0;
        while (offset < chunk.length) {
            if (frameOffset == currentFrame.length) {
                currentFrame = frames.take();
                frameOffset = 0;
            }
            int length = Math.min(chunk.length - offset, currentFrame.length - frameOffset);
            System.arraycopy(currentFrame, frameOffset, chunk, offset, length);
            frameOffset += length;
            offset += length;
        }
    }

    @Override
    public void onRecordAudioFrame(IAudioFrame frame) {
        ByteBuffer buffer = frame.getDataBuffer();
        if (buffer == null || !buffer.hasRemaining()) return;
        byte[] copy = new byte[Math.min(frame.data_size(), buffer.remaining())];
        if (copy.length == 0) return;
        buffer.duplicate().get(copy);
        if (!frames.offer(copy)) {
            frames.poll();
            frames.offer(copy);
        }
    }

    @Override public void onPlaybackAudioFrame(IAudioFrame frame) {}
    @Override public void onRemoteUserAudioFrame(String streamId, StreamInfo stream, IAudioFrame frame) {}
    @Override public void onMixedAudioFrame(IAudioFrame frame) {}
    @Override public void onCaptureMixedAudioFrame(IAudioFrame frame) {}
}
