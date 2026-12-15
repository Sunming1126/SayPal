import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/voice_chat_providers.dart';
import 'device_english_speech.dart';
import 'voice_conversation_controller.dart';
import 'voice_conversation_providers.dart';

/// Page-owned replay for streamed subtitles, saved text and local greetings.
/// Audio from a live transport is stopped by the conversation controller.
class VoiceMessagePlayer {
  final _device = DeviceEnglishSpeech();
  final _cache = <String, Uint8List>{};
  int _generation = 0;

  void stop({bool clearCache = false}) {
    ++_generation;
    if (clearCache) _cache.clear();
    unawaited(_device.stop());
  }

  Future<void> play(
    BuildContext context,
    WidgetRef ref,
    VoiceConversationController controller,
    VoiceMessage message,
  ) async {
    if (message.child || message.text.trim().isEmpty) return;
    final provider = voiceConversationProvider(controller.context);
    final generation = ++_generation;
    bool isCurrent() {
      if (generation != _generation ||
          !context.mounted ||
          !identical(controller, ref.read(provider.notifier))) {
        return false;
      }
      final state = ref.read(provider);
      return state.canStartTurn && !state.isMuted;
    }

    await _device.stop();
    if (!isCurrent()) return;
    if (ref.read(provider).phase == VoicePhase.ready) {
      try {
        final bytes =
            message.audio ??
            _cache[message.text] ??
            await ref
                .read(rtcVoiceSessionApiProvider)
                .synthesizeReplay(message.text);
        if (!isCurrent()) return;
        if (bytes.isNotEmpty && ref.read(provider).phase == VoicePhase.ready) {
          if (_cache.length >= 8) _cache.remove(_cache.keys.first);
          _cache[message.text] = bytes;
          await controller.playAudio(bytes);
          return;
        }
      } on Exception {
        // RTC can still be available while the separate TTS resource is down.
      }
    }
    if (!isCurrent()) return;
    final spoken = await _device.speak(message.text, isCurrent: isCurrent);
    if (context.mounted && !spoken && isCurrent()) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('暂时无法朗读，请稍后重试。')));
    }
  }
}
