import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Some model versions return Markdown despite a plain-text request. Only
/// headings and emphasis are interpreted, never links, HTML or other markup.
class IeltsFeedbackText extends StatelessWidget {
  const IeltsFeedbackText(this.text, {super.key});

  final String text;
  static final _heading = RegExp(r'^#{1,6}\s+');
  static final _strong = RegExp(r'\*\*([^*\n]+)\*\*');
  static const _body = TextStyle(
    fontSize: 15,
    height: 1.55,
    color: AppColors.textPrimary,
  );

  @override
  Widget build(BuildContext context) {
    if (!text.contains('**') && !text.contains('#')) {
      return SelectableText(text, style: _body);
    }
    final spans = <TextSpan>[];
    for (final line in text.trim().split('\n')) {
      final row = line.trim();
      final heading = _heading.hasMatch(row);
      final body = row.replaceFirst(_heading, '');
      if (spans.isNotEmpty) spans.add(const TextSpan(text: '\n'));
      var offset = 0;
      final parts = <TextSpan>[];
      for (final match in _strong.allMatches(body)) {
        if (offset < match.start) {
          parts.add(TextSpan(text: body.substring(offset, match.start)));
        }
        parts.add(
          TextSpan(
            text: match[1],
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
        offset = match.end;
      }
      if (offset < body.length) {
        parts.add(TextSpan(text: body.substring(offset)));
      }
      spans.add(
        TextSpan(
          style: heading
              ? const TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                )
              : null,
          children: parts,
        ),
      );
    }
    return SelectableText.rich(TextSpan(style: _body, children: spans));
  }
}
