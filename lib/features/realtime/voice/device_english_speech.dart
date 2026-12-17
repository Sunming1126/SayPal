import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// English playback when the app's cloud synthesis resource is unavailable.
class DeviceEnglishSpeech {
  FlutterTts? _speech;

  Future<bool> speak(String text, {required bool Function() isCurrent}) async {
    try {
      final speech = _speech ??= FlutterTts();
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await speech.autoStopSharedSession(false);
      }
      await speech.awaitSpeakCompletion(true);
      if (await speech.setLanguage('en-US') != 1 || !isCurrent()) {
        return false;
      }
      return await speech.speak(text) == 1;
    } on Exception {
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _speech?.stop();
    } on Exception {
      // Disposal or a missing engine can leave nothing to stop.
    }
  }
}
