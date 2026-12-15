import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/ielts_speaking_mock.dart';

class IeltsExaminerTitle extends StatelessWidget {
  const IeltsExaminerTitle({super.key});

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('雅思口语'),
      SizedBox(width: 8),
      DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Text(
            'AI 考官',
            style: TextStyle(fontSize: 12, color: AppColors.primaryDark),
          ),
        ),
      ),
    ],
  );
}

/// Keep the bank number stable during follow-ups, even on narrow screens.
class IeltsExaminerHeader extends StatelessWidget {
  const IeltsExaminerHeader({required this.attempt, super.key});

  final IeltsSpeakingAttempt attempt;

  @override
  Widget build(BuildContext context) {
    final status = [
      attempt.singlePart ? '单项' : '整套',
      attempt.part.label,
      if (attempt.finished)
        '已完成'
      else
        '${attempt.questionIndex + 1}/${attempt.questionCount}',
      if (!attempt.finished && attempt.isFollowUp) '追问',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          Text(
            attempt.mock.title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 2),
          Text(
            status.join(' · '),
            style: TextStyle(
              fontSize: 13,
              color: !attempt.finished && attempt.isFollowUp
                  ? AppColors.primaryDark
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
