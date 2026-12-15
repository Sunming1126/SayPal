import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../learning_mode/models/learning_mode.dart';
import '../../learning_mode/providers/learning_mode_providers.dart';
import '../../realtime/voice/conversation_context.dart';
import '../../realtime/voice/pages/practice_conversation_page.dart';
import '../providers/practice_providers.dart';

class RoleplaySessionPage extends ConsumerWidget {
  const RoleplaySessionPage({required this.scenarioId, this.level, super.key});
  final String scenarioId;
  final String? level;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(roleplayCatalogProvider)
      .when(
        loading: () => const Scaffold(body: LoadingView()),
        error: (_, _) => const Scaffold(
          body: ErrorStateView(title: '场景加载失败', message: ''),
        ),
        data: (items) {
          final matches = items.where((e) => e.id == scenarioId).toList();
          if (matches.isEmpty) {
            return const Scaffold(
              body: ErrorStateView(title: '场景不存在', message: ''),
            );
          }
          final scene = matches.first;
          final profile = level == null && scene.variants.isNotEmpty
              ? ref.watch(learningModeProvider)
              : const AsyncData<LearningMode?>(null);
          if (profile.isLoading && !profile.hasValue) {
            return const Scaffold(body: LoadingView());
          }
          final selectedLevel =
              LearningMode.parse(level) ?? profile.valueOrNull;
          final s = scene.forLevel(selectedLevel) ?? scene.forLevel(null)!;
          return PracticeConversationPage(
            context: ConversationContext(
              kind: ConversationKind.roleplay,
              catalogId: s.id,
              title: s.title,
              learnerRole: s.learnerRole,
              aiRole: s.aiRole,
              situation: s.situation,
              roleplayLevel: s.variantLevel,
              learningMode: s.variantLevel ?? s.learningMode,
              goalCriteria: s.goalCriteria,
              objectives: s.objectives,
            ),
            welcome: s.opening,
            beginnerWelcome: s.beginnerOpening,
            objectives: s.objectives,
            finishedLabel: '情景练习结束',
          );
        },
      );
}
