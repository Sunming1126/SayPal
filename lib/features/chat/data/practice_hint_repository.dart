import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/voice_chat_providers.dart';
import '../../realtime/voice/rtc_voice_transport.dart';

final practiceHintRepositoryProvider = Provider<PracticeHintRepository>(
  (ref) => PracticeHintRepository(ref.watch(rtcVoiceSessionApiProvider)),
);

class PracticeHintRepository {
  PracticeHintRepository(this._api);

  final RtcVoiceSessionApi _api;

  /// Keep the last suggestion private to this sheet, even across retries.
  Future<String> Function() loader(Map<String, dynamic> context) {
    String? previous;
    return () async {
      final hint = await generate({
        ...context,
        if (previous != null)
          'previousHint': String.fromCharCodes(previous!.runes.take(600)),
      });
      previous = hint;
      return hint;
    };
  }

  Future<String> generate(Map<String, dynamic> context) async {
    final response = await _api.post(
      'practice/hint',
      context,
      timeout: const Duration(seconds: 40),
    );
    final hint = response['hint'];
    if (hint is! String || hint.trim().isEmpty) {
      throw const FormatException('Invalid practice hint');
    }
    return hint.trim();
  }
}
