import 'package:flutter/material.dart';

import '../models/ielts_speaking_mock.dart';

class IeltsSpeakingControls extends StatelessWidget {
  const IeltsSpeakingControls({
    super.key,
    required this.part,
    required this.canChangePart,
    required this.onSelectPart,
    required this.onTranslate,
  });

  final IeltsSpeakingPart part;
  final bool canChangePart;
  final ValueChanged<IeltsSpeakingPart> onSelectPart;
  final VoidCallback? onTranslate;

  @override
  Widget build(BuildContext context) => Wrap(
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
  );
}
