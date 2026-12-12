import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../learning_mode/providers/learning_mode_providers.dart';
import 'conversation_context.dart';
import 'buffered_pcm_recorder.dart';
import 'voice_conversation_controller.dart';
import 'voice_transport.dart';

final voiceTransportFactoryProvider = Provider<VoiceTransport Function()>(
  (ref) => throw StateError('Voice transport must be injected by app'),
);

final pcmRecorderFactoryProvider = Provider<PcmRecorderFactory>(
  (ref) => BufferedPcmRecorder.new,
);

final nativeVoiceRecordingProvider = Provider<bool>((ref) => false);

final voicePracticeSinkProvider =
    Provider<VoicePracticeSink>((ref) => (_, __, ___) async {});

final voiceConversationProvider = StateNotifierProvider.autoDispose
    .family<VoiceConversationController, VoiceChatState, ConversationContext>(
  (ref, context) => VoiceConversationController(
    ref.watch(voiceTransportFactoryProvider),
    context: context,
    loadLearningMode: () => ref.read(learningModeProvider.future),
    savePractice: ref.watch(voicePracticeSinkProvider),
    recorderFactory: ref.watch(pcmRecorderFactoryProvider),
    useTransportRecording: ref.watch(nativeVoiceRecordingProvider),
  ),
);
