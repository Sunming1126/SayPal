import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/vocab_models.dart';

class WordDefinitionRows extends StatelessWidget {
  const WordDefinitionRows({
    required this.senses,
    this.maxLines,
    this.style,
    super.key,
  });

  final Iterable<WordSense> senses;
  final int? maxLines;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final sense in senses)
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (sense.partOfSpeech case final String label) ...[
                Flexible(flex: 2, child: _WordPartOfSpeech(label)),
                const SizedBox(width: 8),
              ],
              Expanded(
                flex: 4,
                child: Text(
                  sense.meaningZh,
                  style: style,
                  maxLines: maxLines,
                  overflow: maxLines == null ? null : TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _WordPartOfSpeech extends StatelessWidget {
  const _WordPartOfSpeech(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.primarySoft,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.primary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}
