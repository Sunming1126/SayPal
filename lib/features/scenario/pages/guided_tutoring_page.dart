import 'package:flutter/material.dart';

import '../../realtime/voice/conversation_context.dart';
import '../../realtime/voice/pages/practice_conversation_page.dart';
import '../data/tutoring_catalog.dart';

ConversationContext guidedTutoringContext(TutoringLesson lesson) {
  final guide = lesson.guide!;
  return ConversationContext(
    kind: ConversationKind.customRoleplay,
    isTutoring: true,
    learningMode: guide.level,
    title: '${lesson.title} · ${guide.level.label}',
    aiRole: '英语口语家教',
    learnerRole: '英语学习者',
    situation:
        '开场问题已展示：${guide.opening} 结合回答逐步练习三个目标，每轮只追问一点，'
        '遇到困难时示范句型 ${guide.starter} 最后给一句具体的改进建议。',
    objectives: guide.goals,
  );
}

class GuidedTutoringPage extends StatefulWidget {
  const GuidedTutoringPage({required this.lesson, super.key});

  final TutoringLesson lesson;

  @override
  State<GuidedTutoringPage> createState() => _GuidedTutoringPageState();
}

class _GuidedTutoringPageState extends State<GuidedTutoringPage> {
  late final _session = guidedTutoringContext(widget.lesson);

  @override
  Widget build(BuildContext context) => PracticeConversationPage(
    context: _session,
    welcome: widget.lesson.guide!.opening,
    objectives: _session.objectives,
    finishedLabel: '专项课练习结束',
    showFavorite: false,
  );
}
