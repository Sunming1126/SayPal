import 'package:flutter/material.dart';

import '../models/ielts_practice_progress.dart';
import 'ielts_feedback_text.dart';

Future<void> showIeltsPracticeHistory(
  BuildContext context,
  IeltsPracticeProgress progress,
) {
  final attempt = progress.attempt;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .7,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              attempt.mock.title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              '${attempt.scope} · 已答 ${attempt.reportAnswers.length} 题'
              '${attempt.finished ? ' · 已完成' : ' · ${attempt.part.label} 第 ${attempt.questionIndex + 1} 题'}',
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(attempt.finished ? '返回练习结果' : '继续练习'),
            ),
            const SizedBox(height: 18),
            Text('本套题最近的报告', style: Theme.of(context).textTheme.titleMedium),
            if (progress.reports.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('完成整套或单项练习后，可在这里回看报告。'),
              ),
            for (final report in progress.reports)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('${report.scope} · 已答 ${report.count} 题'),
                subtitle: Text(_formatDate(report.createdAt)),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: IeltsFeedbackText(report.feedback),
                  ),
                ],
              ),
          ],
        ),
      ),
    ),
  );
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}  ${two(local.hour)}:${two(local.minute)}';
}
