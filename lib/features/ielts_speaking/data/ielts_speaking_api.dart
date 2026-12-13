import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/voice_chat_providers.dart';
import '../../realtime/voice/rtc_voice_transport.dart';

final ieltsSpeakingApiProvider = Provider<IeltsSpeakingApi>(
  (ref) => IeltsSpeakingApi(ref.watch(rtcVoiceSessionApiProvider)),
);

class IeltsSpeakingApi {
  IeltsSpeakingApi(this._api);

  final RtcVoiceSessionApi _api;

  Future<String> transcribe(Uint8List pcm) async {
    final response = await _api.post('ielts/speaking/transcribe', {
      'pcm': base64Encode(pcm),
    }, timeout: const Duration(seconds: 65));
    return (response['text'] as String).trim();
  }

  Future<String> feedback(List<Map<String, dynamic>> answers) async {
    final response = await _api.post('ielts/speaking/feedback', {
      'answers': answers,
    }, timeout: const Duration(seconds: 40));
    return response['feedback'] as String;
  }

  Future<String> translate(String text) async {
    final response = await _api.post('translate', {'text': text});
    return response['translation'] as String;
  }

  Future<Uint8List> speak(String text) async {
    final response = await _api.post('speak', {
      'text': text,
    }, timeout: const Duration(seconds: 32));
    return base64Decode(response['audio'] as String);
  }
}
