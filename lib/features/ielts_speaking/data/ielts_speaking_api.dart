import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/voice_chat_providers.dart';
import '../../realtime/voice/rtc_voice_transport.dart';

final ieltsSpeakingApiProvider = Provider<IeltsSpeakingApi>(
  (ref) => IeltsSpeakingApi(ref.watch(rtcVoiceSessionApiProvider)),
);

class IeltsSpeakingApi {
  IeltsSpeakingApi(this._api);

  final RtcVoiceSessionApi _api;

  String _field(
    Map<String, dynamic> result,
    String key, {
    bool allowEmpty = false,
  }) {
    final value = result[key];
    if (value is! String || (!allowEmpty && value.trim().isEmpty)) {
      throw FormatException('Missing IELTS response field $key');
    }
    return value.trim();
  }

  static Map<String, String> _encodeRecording(Uint8List pcm) {
    final compressed = gzip.encode(pcm);
    return {
      if (compressed.length < pcm.length)
        'pcmGzip': base64Encode(compressed)
      else
        'pcm': base64Encode(pcm),
    };
  }

  Future<String> transcribe(Uint8List pcm) async {
    // A long Part 2 recording is nearly 4 MB. Keep the bubble animation
    // responsive while compressing and encoding the audio for upload.
    final payload = pcm.length >= 128 * 1024
        ? await compute(_encodeRecording, pcm)
        : _encodeRecording(pcm);
    final response = await _api.post(
      'ielts/speaking/transcribe',
      payload,
      timeout: const Duration(seconds: 125),
    );
    return _field(response, 'text', allowEmpty: true);
  }

  Future<String> feedback(List<Map<String, dynamic>> answers) async {
    final response = await _api.post('ielts/speaking/feedback', {
      'answers': answers,
    }, timeout: const Duration(seconds: 40));
    return _field(response, 'feedback');
  }

  Future<String> translate(String text) async {
    final response = await _api.post('translate', {'text': text});
    return _field(response, 'translation');
  }

  Future<Uint8List> speak(String text) async {
    final response = await _api.post('speak', {
      'text': text,
    }, timeout: const Duration(seconds: 32));
    return base64Decode(_field(response, 'audio'));
  }
}
