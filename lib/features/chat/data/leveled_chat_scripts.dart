import '../../learning_mode/models/learning_mode.dart';
import '../models/chat_persona.dart';

List<ChatDemoTurn> demoScriptFor(ChatPersona persona, LearningMode? mode) {
  if (mode == null) return persona.demoScriptEn;
  return switch (mode) {
    LearningMode.beginner => const [
      ChatDemoTurn(
        aiText: 'Hi! Park or zoo?',
        aiTextZh: '你好！去公园还是动物园？',
        suggestions: ['Park.', 'Zoo, please.'],
      ),
      ChatDemoTurn(
        aiText: 'Good choice! Sun or rain?',
        aiTextZh: '选得好！是晴天还是雨天？',
        suggestions: ['It is sunny.', 'It is rainy.'],
      ),
      ChatDemoTurn(
        aiText: 'Well done! See you soon.',
        aiTextZh: '说得好！下次见。',
        suggestions: ['See you!'],
      ),
    ],
    LearningMode.intermediate => const [
      ChatDemoTurn(
        aiText: 'What would you like to do this weekend, and why?',
        aiTextZh: '这个周末你想做什么？为什么？',
        suggestions: [
          'I’d like to go to the park because I enjoy being outdoors.',
        ],
      ),
      ChatDemoTurn(
        aiText: 'How would you change your plan if it rained?',
        aiTextZh: '如果下雨，你会怎么调整计划？',
        suggestions: ['If it rained, I’d visit the museum instead.'],
      ),
      ChatDemoTurn(
        aiText:
            'Good work explaining your plan. You can use “instead” to make a change clear.',
        aiTextZh: '你解释得很清楚。用 instead 可以说清楚替代方案。',
        suggestions: ['We could go to the museum instead.'],
      ),
    ],
    LearningMode.advanced => const [
      ChatDemoTurn(
        aiText:
            'How would you persuade a friend to change weekend plans when both the weather and budget are uncertain?',
        aiTextZh: '天气和预算都不确定时，你会怎么说服朋友改周末的计划？',
        suggestions: [
          'I’d suggest a free indoor backup and agree on when to switch plans.',
        ],
      ),
      ChatDemoTurn(
        aiText:
            'Suppose the indoor option is farther away. What trade-off would make it worth choosing?',
        aiTextZh: '假设室内选项离得更远，什么情况下仍值得选它？',
        suggestions: [
          'The extra travel is worth it if we can still get there safely and spend enough time together.',
        ],
      ),
      ChatDemoTurn(
        aiText:
            'Try leading with your recommendation, then state the condition that would change it.',
        aiTextZh: '试试先说你的建议，再补充什么条件会让你改变主意。',
        suggestions: ['I’d choose the museum, provided the journey is safe.'],
      ),
    ],
  };
}
