import 'package:flutter/material.dart';

import '../../learning_mode/models/learning_mode.dart';

class LearningModeFilter extends StatelessWidget {
  const LearningModeFilter({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final LearningMode? value;
  final ValueChanged<LearningMode?> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final mode in [null, ...LearningMode.values])
        ChoiceChip(
          label: Text(mode?.label ?? '全部'),
          selected: value == mode,
          onSelected: (_) => onChanged(mode),
        ),
    ],
  );
}
