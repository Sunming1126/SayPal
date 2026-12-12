import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';
import '../providers/learning_mode_providers.dart';
import 'learning_mode_picker.dart';

class LearningModeTile extends ConsumerWidget {
  const LearningModeTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final mode = ref.watch(learningModeProvider);
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(Icons.school_outlined),
        title: const Text('学习模式'),
        subtitle: Text(mode.valueOrNull?.label ?? '选择适合自己的练习难度'),
        trailing: const Icon(Icons.chevron_right),
        onTap: session.isLoading || mode.isLoading
            ? null
            : () => showLearningModePicker(
                context,
                userId: session.valueOrNull?.userId,
                selected: mode.valueOrNull,
              ),
      ),
    );
  }
}
