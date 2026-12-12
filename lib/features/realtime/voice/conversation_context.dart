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
    this.roleplayLevel,
    this.goalCriteria,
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
  final LearningMode? roleplayLevel;
  final RoleplayGoalCriteria? goalCriteria;

  String get roleplayRoute =>
      '/scenario/roleplay/$catalogId'
      '${roleplayLevel == null ? '' : '?level=${roleplayLevel!.name}'}';

  bool get needsConfiguration =>
      kind != ConversationKind.freeChat || learningMode != null;

  ConversationContext withLearningMode(LearningMode? mode) {
    if (learningMode == mode) return this;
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
      roleplayLevel: roleplayLevel,
      goalCriteria: goalCriteria,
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
    if (roleplayLevel != null) 'roleplayLevel': roleplayLevel!.name,
  };
}
