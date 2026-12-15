import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Set on Android builds using automatic installation authorization. Other
/// platforms and explicitly provisioned clients keep their existing auth.
final voiceSessionProvider = Provider<VoiceSession?>((ref) => null);

abstract interface class VoiceSession {
  /// If another request has already replaced [rejectedToken], reuse its result.
  Future<String> accessToken({String? rejectedToken});
}
