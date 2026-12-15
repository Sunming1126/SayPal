import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../realtime/voice/reply_translations.dart';
import '../../realtime/voice/widgets/voice_feedback_widgets.dart';
import '../../vocabulary/widgets/word_lookup_text.dart';
import '../voice/voice_chat_controller.dart';

class ChatMessageBubble extends StatefulWidget {
  const ChatMessageBubble({
    required this.message,
    required this.canReplay,
    required this.translation,
    required this.onReplay,
    required this.onTranslation,
    this.source = '自由对话',
    this.canFetchAudio = false,
    super.key,
  });

  final VoiceMessage message;

  /// Replay needs the session ready AND sound not muted.
  final bool canReplay;
  final ReplyTranslation translation;
  final VoidCallback onReplay;
  final VoidCallback onTranslation;
  final String source;
  final bool canFetchAudio;

  @override
  State<ChatMessageBubble> createState() => ChatMessageBubbleState();
}

class ChatMessageBubbleState extends State<ChatMessageBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VoiceMessage message = widget.message;
    final double bubbleMaxWidth =
        MediaQuery.sizeOf(context).width * (message.child ? .78 : .76);
    final Widget bubble = Align(
      alignment: message.child ? Alignment.centerRight : Alignment.centerLeft,
      child: Row(
        mainAxisAlignment: message.child
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Flexible(
            child: Container(
              key: ValueKey<String>('chat-message-${message.displayId}'),
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(15),
              constraints: BoxConstraints(maxWidth: bubbleMaxWidth),
              decoration: BoxDecoration(
                color: message.child
                    ? AppColors.surface
                    : const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(22),
                  topRight: const Radius.circular(22),
                  bottomLeft: Radius.circular(message.child ? 22 : 7),
                  bottomRight: Radius.circular(message.child ? 7 : 22),
                ),
                border: Border.all(color: AppColors.outline),
                boxShadow: AppColors.softShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (message.isProvisional) const VoiceTranscribingLabel(),
                  WordLookupText(
                    message.text,
                    source: widget.source,
                    style: const TextStyle(
                      fontSize: 19,
                      height: 1.35,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (widget.translation.text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        widget.translation.text,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  if (message.correction.isNotEmpty)
                    Theme(
                      data: Theme.of(
                        context,
                      ).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: EdgeInsets.zero,
                        title: const Text(
                          '这样说更自然',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              message.correction,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (!message.child)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          IconButton.filled(
                            key: ValueKey<String>('translation-${message.id}'),
                            tooltip: widget.translation.tooltip,
                            onPressed: widget.onTranslation,
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.surface,
                              foregroundColor: AppColors.primary,
                              minimumSize: const Size(40, 40),
                              padding: const EdgeInsets.all(9),
                              elevation: 1,
                            ),
                            icon: const Icon(Icons.translate_rounded, size: 20),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            key: ValueKey<String>('replay-${message.id}'),
                            tooltip: '再听一次',
                            onPressed:
                                widget.canReplay &&
                                    (message.audio != null ||
                                        widget.canFetchAudio)
                                ? widget.onReplay
                                : null,
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.surface,
                              foregroundColor: AppColors.textPrimary,
                              disabledBackgroundColor: AppColors.surface
                                  .withValues(alpha: .72),
                              disabledForegroundColor: AppColors.textSecondary
                                  .withValues(alpha: .5),
                              minimumSize: const Size(40, 40),
                              padding: const EdgeInsets.all(9),
                              elevation: 1,
                            ),
                            icon: const Icon(Icons.volume_up_rounded, size: 20),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return bubble;
    return FadeTransition(
      opacity: _controller,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, .08),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut)),
        child: bubble,
      ),
    );
  }
}
