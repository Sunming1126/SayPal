import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/practice_storage_scope.dart';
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

final autoCallProvider = Provider<bool>((ref) => true);

final nativeVoiceRecordingProvider = Provider<bool>((ref) => false);

final voicePracticeSinkProvider =
    Provider<VoicePracticeSink>((ref) => (_, _, _) async {});

final voiceConversationProvider = StateNotifierProvider.autoDispose
    .family<VoiceConversationController, VoiceChatState, ConversationContext>(
  (ref, context) {
    if (context.kind == ConversationKind.freeChat) {
      // Tear down a live room and pending callbacks when its owner changes.
      ref.watch(practiceStorageScopeProvider.select((scope) => scope.key('chat')));
    }
    return VoiceConversationController(
      ref.watch(voiceTransportFactoryProvider),
      context: context,
      loadLearningMode: () => ref.read(learningModeProvider.future),
      savePractice: ref.watch(voicePracticeSinkProvider),
      recorderFactory: ref.watch(pcmRecorderFactoryProvider),
      useTransportRecording: ref.watch(nativeVoiceRecordingProvider),
    );
  },
);
