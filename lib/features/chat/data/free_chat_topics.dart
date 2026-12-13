import '../../learning_mode/models/learning_mode.dart';

part 'free_chat_beginner_topics.dart';
part 'free_chat_intermediate_topics.dart';
part 'free_chat_advanced_topics.dart';

typedef FreeChatTopic = ({String title, String question, String artwork});

enum FreeChatTopicCategory {
  food('美食'),
  daily('生活与健康'),
  family('家庭与朋友'),
  school('学校与学习'),
  nature('动物与自然'),
  weather('天气与穿衣'),
  travel('旅行与出行'),
  sports('游戏与运动'),
  communication('礼貌与沟通'),
  observations('颜色和数字'),
  expression('描述与表达'),
  technology('科技与媒体'),
  community('节日与社区'),
  culture('文化与社会'),
  university('大学与科研'),
  career('实习与协商'),
  evidence('数据与证据'),
  digitalEthics('科技与伦理'),
  publicIssues('公共议题');

  const FreeChatTopicCategory(this.label);

  final String label;
}

Map<FreeChatTopicCategory, List<FreeChatTopic>> freeChatTopics(
  LearningMode? mode,
) => switch (mode) {
  LearningMode.beginner => _beginnerTopics,
  LearningMode.advanced => _advancedTopics,
  LearningMode.intermediate || null => _intermediateTopics,
};

List<FreeChatTopic> recommendedFreeChatTopics(LearningMode? mode) {
  final catalog = freeChatTopics(mode);
  final categories = switch (mode) {
    LearningMode.beginner => const [
      FreeChatTopicCategory.food,
      FreeChatTopicCategory.family,
      FreeChatTopicCategory.nature,
      FreeChatTopicCategory.school,
      FreeChatTopicCategory.communication,
      FreeChatTopicCategory.sports,
    ],
    LearningMode.advanced => const [
      FreeChatTopicCategory.career,
      FreeChatTopicCategory.evidence,
      FreeChatTopicCategory.digitalEthics,
      FreeChatTopicCategory.university,
      FreeChatTopicCategory.communication,
      FreeChatTopicCategory.publicIssues,
    ],
    LearningMode.intermediate || null => const [
      FreeChatTopicCategory.school,
      FreeChatTopicCategory.travel,
      FreeChatTopicCategory.family,
      FreeChatTopicCategory.technology,
      FreeChatTopicCategory.daily,
      FreeChatTopicCategory.food,
    ],
  };
  return [for (final category in categories) catalog[category]!.first];
}
