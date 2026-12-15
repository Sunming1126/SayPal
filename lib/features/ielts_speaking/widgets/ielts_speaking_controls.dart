import 'package:flutter/material.dart';

import '../models/ielts_speaking_mock.dart';

class IeltsSpeakingControls extends StatelessWidget {
  const IeltsSpeakingControls({
    super.key,
    required this.part,
    required this.singlePart,
    required this.canChangePart,
    required this.onSelectPart,
    required this.onTranslate,
  });

  final IeltsSpeakingPart part;
  final bool singlePart;
  final bool canChangePart;
  final ValueChanged<IeltsSpeakingPart?> onSelectPart;
  final VoidCallback? onTranslate;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      PopupMenuButton<int>(
        key: const ValueKey('ielts-part-picker'),
        tooltip: '选择整套模拟或单项练习',
        enabled: canChangePart,
        initialValue: singlePart ? part.index : -1,
        onSelected: (index) =>
            onSelectPart(index == -1 ? null : IeltsSpeakingPart.values[index]),
        itemBuilder: (_) => [
          const PopupMenuItem(value: -1, child: Text('整套模拟 · Part 1–3')),
          const PopupMenuDivider(),
          const PopupMenuItem<int>(
            enabled: false,
            height: 30,
            child: Text('单项练习 · 答完本部分后出报告', style: TextStyle(fontSize: 12)),
          ),
          for (final choice in IeltsSpeakingPart.values)
            PopupMenuItem(
              value: choice.index,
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

class IeltsTurnTimer extends StatelessWidget {
  const IeltsTurnTimer({
    required this.seconds,
    required this.onReady,
    super.key,
  });

  final int seconds;
  final VoidCallback? onReady;

  @override
  Widget build(BuildContext context) {
    final preparing = onReady != null;
    final time =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    final urgent = !preparing && seconds <= 10;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      children: [
        Text(
          preparing ? '准备 · $time' : '剩余 $time · 到时自动提交',
          style: TextStyle(
            color: urgent ? Theme.of(context).colorScheme.error : null,
            fontWeight: urgent ? FontWeight.bold : FontWeight.w500,
          ),
        ),
        if (preparing)
          TextButton(onPressed: onReady, child: const Text('准备好了')),
      ],
    );
  }
}

class IeltsCueCard extends StatelessWidget {
  const IeltsCueCard({required this.mock, super.key});
  final IeltsSpeakingMock mock;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final bullet in mock.bullets) Text('• $bullet')],
      ),
    ),
  );
}
