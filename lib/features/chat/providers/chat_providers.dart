import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../learning_mode/models/learning_mode.dart';
import '../../learning_mode/providers/learning_mode_providers.dart';
import '../data/leveled_chat_scripts.dart';
import '../data/seed_personas.dart';
import '../models/chat_persona.dart';
import '../../realtime/domain/realtime_tutor_repository.dart';

/// 当前选中的 AI 角色。
final selectedPersonaProvider =
    NotifierProvider.autoDispose<SelectedPersonaController, ChatPersona>(
  SelectedPersonaController.new,
);

final class SelectedPersonaController
    extends AutoDisposeNotifier<ChatPersona> {
  @override
  ChatPersona build() => kSeedPersonas.first;

  void select(ChatPersona persona) {
    state = persona;
  }
}

/// 会话请求：跟随选中角色变化（切换角色后由页面重新拉起会话）。
final chatSessionRequestProvider = Provider.autoDispose<RealtimeSessionRequest>(
  (ref) {
    final ChatPersona persona = ref.watch(selectedPersonaProvider);
    final mode = ref.watch(learningModeProvider).valueOrNull;
    final style = switch (mode) {
      LearningMode.intermediate => '鼓励初高中生用完整英文句子解释原因和举例。',
      LearningMode.advanced => '用自然英语和大学生交流，追问依据与取舍，适时反馈表达结构。',
      LearningMode.beginner => '温和引导初学者，一次问一个短问题，卡住时给选项或示范。',
      null => '请使用简短、简单的英文短句。',
    };
    return RealtimeSessionRequest(
      sessionId: 'chat-${persona.id}',
      tutorName: persona.name,
      tutorPersonaPrompt:
          '你是一位英语陪练，名字叫${persona.name}。'
          '性格：${persona.personalityZh}。$style',
      script: demoScriptFor(persona, mode)
          .map(
            (ChatDemoTurn turn) => DemoScriptTurn(
              aiTextEn: turn.aiText,
              aiTextZh: turn.aiTextZh,
              suggestions: turn.suggestions,
              // 自由聊天不评分。
              keywords: const <String>[],
            ),
          )
          .toList(),
    );
  },
);
