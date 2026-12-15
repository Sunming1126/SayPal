import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../chat/voice/voice_chat_controller.dart';
import '../../chat/widgets/chat_message_bubble.dart';
import '../../realtime/voice/reply_translations.dart';
import '../../realtime/voice/widgets/voice_feedback_widgets.dart';
import '../models/ielts_speaking_mock.dart';
import 'ielts_speaking_controls.dart';

/// The provisional voice turn is only a display item. It never becomes part of
/// the saved answer history, examiner context or report until it has text.
class IeltsPracticeDialogue extends StatelessWidget {
  const IeltsPracticeDialogue({
    super.key,
    required this.messages,
    required this.pendingVoice,
    required this.cue,
    required this.canReplay,
    required this.translations,
    required this.onReplay,
    required this.onTranslate,
    required this.examining,
    required this.reporting,
    required this.offline,
  });

  final List<VoiceMessage> messages;
  final VoiceMessage? pendingVoice;
  final IeltsSpeakingMock? cue;
  final bool canReplay;
  final Set<String> translations;
  final ValueChanged<VoiceMessage> onReplay;
  final ValueChanged<VoiceMessage> onTranslate;
  final bool examining;
  final bool reporting;
  final bool offline;

  Widget _bubble(VoiceMessage message) => ChatMessageBubble(
    key: ValueKey(message.id),
    message: message,
    source: '雅思口语',
    canReplay: canReplay,
    canFetchAudio: true,
    translation: translations.contains(message.id)
        ? ReplyTranslation.expanded(message.translation)
        : const ReplyTranslation.hidden(),
    onReplay: () => onReplay(message),
    onTranslation: () => onTranslate(message),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final message in messages) _bubble(message),
      if (cue != null) IeltsCueCard(mock: cue!),
      if (pendingVoice != null) _bubble(pendingVoice!),
      if (pendingVoice != null || examining || reporting)
        XiaolanThinkingBubble(
          key: const ValueKey('ai-thinking'),
          semanticsLabel: reporting ? '正在生成练习报告' : 'AI 考官正在回复',
        )
      else if (offline)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'AI 考官暂时不可用，本轮按题库继续。',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
        ),
    ],
  );
}
