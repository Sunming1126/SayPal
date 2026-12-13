import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../realtime/voice/widgets/hold_to_talk.dart';
import '../models/ielts_speaking_mock.dart';

class IeltsSpeakingControls extends StatelessWidget {
  const IeltsSpeakingControls({
    super.key,
    required this.part,
    required this.canChangePart,
    required this.canRecord,
    required this.recording,
    required this.onSelectPart,
    required this.onTranslate,
    required this.onStart,
    required this.onStop,
    required this.onCancel,
  });

  final IeltsSpeakingPart part;
  final bool canChangePart;
  final bool canRecord;
  final bool recording;
  final ValueChanged<IeltsSpeakingPart> onSelectPart;
  final VoidCallback? onTranslate;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final longTurn = part == IeltsSpeakingPart.longTurn;
    final mic = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 37,
          backgroundColor: recording
              ? AppColors.coral
              : canRecord
              ? AppColors.primary
              : AppColors.surfaceMuted,
          foregroundColor: canRecord || recording
              ? Colors.white
              : AppColors.textSecondary,
          child: Icon(
            recording ? Icons.stop_rounded : Icons.mic_rounded,
            size: 34,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          longTurn
              ? (recording ? '点击结束陈述' : '点击开始陈述')
              : (recording ? '松手发送' : '按住说英语'),
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ],
    );
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PopupMenuButton<IeltsSpeakingPart>(
                key: const ValueKey('ielts-part-picker'),
                enabled: canChangePart,
                initialValue: part,
                onSelected: onSelectPart,
                itemBuilder: (_) => [
                  for (final choice in IeltsSpeakingPart.values)
                    PopupMenuItem(
                      value: choice,
                      child: Text('${choice.label} · ${choice.description}'),
                    ),
                ],
                child: Chip(
                  avatar: const Icon(Icons.segment_rounded, size: 17),
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(part.label),
                      const Icon(Icons.expand_more_rounded, size: 17),
                    ],
                  ),
                ),
              ),
              ActionChip(
                avatar: const Icon(Icons.translate_rounded, size: 16),
                label: const Text('翻译'),
                onPressed: onTranslate,
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(28),
              boxShadow: AppColors.softShadow,
            ),
            child: Center(
              child: longTurn
                  ? Semantics(
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: recording
                            ? onStop
                            : (canRecord ? onStart : null),
                        child: mic,
                      ),
                    )
                  : HoldToTalk(
                      enabled: canRecord || recording,
                      onStart: onStart,
                      onRelease: onStop,
                      onCancel: onCancel,
                      cancelBySlidingUp: true,
                      child: mic,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
