import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/learning_mode.dart';
import '../providers/learning_mode_providers.dart';

Future<void> showLearningModePicker(
  BuildContext context, {
  required String? userId,
  LearningMode? selected,
  bool onboarding = false,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !onboarding,
    builder: (_) => _LearningModePicker(
      userId: userId,
      selected: selected,
      onboarding: onboarding,
    ),
  );
}

class _LearningModePicker extends ConsumerStatefulWidget {
  const _LearningModePicker({
    required this.userId,
    required this.selected,
    required this.onboarding,
  });

  final String? userId;
  final LearningMode? selected;
  final bool onboarding;

  @override
  ConsumerState<_LearningModePicker> createState() =>
      _LearningModePickerState();
}

class _LearningModePickerState extends ConsumerState<_LearningModePicker> {
  bool _saving = false;
  bool _failed = false;

  Future<void> _save(LearningMode mode) async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await ref.read(learningModeRepositoryProvider).save(widget.userId, mode);
      if (!mounted) return;
      ref.invalidate(accountLearningModeProvider(widget.userId));
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      scrollable: true,
      title: const Text('学习模式'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final mode in LearningMode.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${mode.label} · ${mode.audience}'),
              subtitle: Text(mode.description),
              selected: mode == widget.selected,
              trailing: mode == widget.selected
                  ? const Icon(Icons.check_circle_outline)
                  : null,
              enabled: !_saving,
              onTap: () => _save(mode),
            ),
          if (_saving) const LinearProgressIndicator(),
          if (_failed) const Text('暂时无法保存，请重试。'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(widget.onboarding ? '稍后再选' : '取消'),
        ),
      ],
    ),
  );
}
