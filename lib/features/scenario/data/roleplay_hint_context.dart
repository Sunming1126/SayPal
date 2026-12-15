import '../../realtime/voice/conversation_context.dart';
import '../../realtime/voice/voice_conversation_controller.dart';

/// Reuse the bilingual hint service for scenes and guided tutoring. Include
/// the locally displayed opening, which is not part of the RTC transcript.
Map<String, dynamic> roleplayHintContext(
  ConversationContext scene,
  List<VoiceMessage> messages, {
  required int completed,
}) {
  String limit(String text, int length) =>
      String.fromCharCodes(text.runes.take(length));
  final recent = messages.reversed
      .where((item) => !item.isProvisional)
      .take(6)
      .toList();
  final last = recent.where((item) => !item.child).firstOrNull;
  final next = scene.goalCriteria != null && completed < scene.objectives.length
      ? scene.objectives[completed]
      : null;
  final dialogue = [
    'Scene: ${scene.title}. Learner: ${scene.learnerRole}. Assistant: ${scene.aiRole}.',
    scene.situation,
    if (next != null)
      'Next learner goal: $next'
    else
      'Practice goals: ${scene.objectives.join(' / ')}',
    for (final message in recent.reversed)
      '${message.child ? 'Learner' : 'Assistant'}: ${limit(message.text, 280)}',
  ].join('\n');
  return {
    'mode': 'chat',
    'learningMode': scene.learningMode?.name ?? 'intermediate',
    'question': limit(last?.text ?? scene.title, 600),
    'dialogue': limit(dialogue, 2500),
  };
}
