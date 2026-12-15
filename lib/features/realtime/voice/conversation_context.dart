import '../../learning_mode/models/learning_mode.dart';
import '../../scenario/models/roleplay_goal_criteria.dart';

/// A constrained conversation description shared by chat, role play and tutor.
/// It is data, never a client-supplied system prompt.
enum ConversationKind {
  freeChat,
  roleplay,
  customRoleplay,
  tutorTranslation,
  tutorEnglishQa,
}

class ConversationContext {
  const ConversationContext({
    required this.kind,
    this.catalogId,
    this.title = '',
    this.learnerRole = '',
    this.aiRole = '',
    this.situation = '',
    this.objectives = const <String>[],
    this.stageIndex = 0,
    this.learningMode,
    this.recentDialogue = const [],
    this.roleplayLevel,
    this.goalCriteria,
    this.isTutoring = false,
  });

  const ConversationContext.freeChat() : this(kind: ConversationKind.freeChat);

  final ConversationKind kind;
  final String? catalogId;
  final String title;
  final String learnerRole;
  final String aiRole;
  final String situation;
  final List<String> objectives;
  final int stageIndex;
  final LearningMode? learningMode;
  /// Only supplied when the learner chooses to resume a saved free chat.
  final List<({bool learner, String text})> recentDialogue;
  final LearningMode? roleplayLevel;
  final RoleplayGoalCriteria? goalCriteria;
  // Guided speaking lessons reuse the bounded custom conversation protocol.
  final bool isTutoring;

  String get roleplayRoute =>
      '/scenario/roleplay/$catalogId'
      '${roleplayLevel == null ? '' : '?level=${roleplayLevel!.name}'}';

  bool get needsConfiguration =>
      kind != ConversationKind.freeChat || learningMode != null ||
      recentDialogue.isNotEmpty;

  ConversationContext withLearningMode(
    LearningMode? mode, {
    List<({bool learner, String text})>? recentDialogue,
  }) {
    if (learningMode == mode && recentDialogue == null) return this;
    return ConversationContext(
      kind: kind,
      catalogId: catalogId,
      title: title,
      learnerRole: learnerRole,
      aiRole: aiRole,
      situation: situation,
      objectives: objectives,
      stageIndex: stageIndex,
      learningMode: mode,
      recentDialogue: recentDialogue ?? this.recentDialogue,
      roleplayLevel: roleplayLevel,
      goalCriteria: goalCriteria,
      isTutoring: isTutoring,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    // Older backends can use the bounded scene fields on a variant request.
    'kind': roleplayLevel != null
        ? ConversationKind.customRoleplay.name
        : kind.name,
    if (catalogId != null) 'catalogId': catalogId,
    if (title.isNotEmpty) 'title': title,
    if (learnerRole.isNotEmpty) 'learnerRole': learnerRole,
    if (aiRole.isNotEmpty) 'aiRole': aiRole,
    if (situation.isNotEmpty) 'situation': situation,
    if (objectives.isNotEmpty) 'objectives': objectives,
    'stageIndex': stageIndex,
    if (learningMode != null) 'learningMode': learningMode!.name,
    if (kind == ConversationKind.freeChat && recentDialogue.isNotEmpty)
      'recentDialogue': [
        for (final line in recentDialogue)
          {'role': line.learner ? 'learner' : 'assistant', 'text': line.text},
      ],
    if (roleplayLevel != null) 'roleplayLevel': roleplayLevel!.name,
  };
}
