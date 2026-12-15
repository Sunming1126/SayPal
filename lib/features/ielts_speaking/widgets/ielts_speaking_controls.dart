import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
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

String _formatTime(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

class IeltsRecordingLimit extends StatelessWidget {
  const IeltsRecordingLimit({required this.limit, super.key});

  final Duration limit;

  @override
  Widget build(BuildContext context) =>
      _RecordingTimePill(text: '最长 ${_formatTime(limit.inSeconds)}');
}

class _RecordingTimePill extends StatelessWidget {
  const _RecordingTimePill({
    required this.text,
    this.active = false,
    this.urgent = false,
  });

  final String text;
  final bool active;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final foreground = urgent
        ? AppColors.danger
        : active
        ? AppColors.primaryDark
        : AppColors.textSecondary;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: urgent
            ? AppColors.coralSoft
            : active
            ? AppColors.primarySoft
            : AppColors.surfaceMuted,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timer_outlined, size: 15, color: foreground),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: urgent ? FontWeight.bold : FontWeight.w600,
                  color: foreground,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
    final time = _formatTime(seconds);
    if (onReady == null) {
      return _RecordingTimePill(
        text: '剩余 $time · 到时自动提交',
        active: true,
        urgent: seconds <= 10,
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      children: [
        Text('准备 · $time', style: const TextStyle(fontWeight: FontWeight.w500)),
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
