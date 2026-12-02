import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

typedef FreeChatTopic = ({String title, String question, IconData icon});

const _topics = <String, List<FreeChatTopic>>{
  '美食': [
    (
      title: '最爱的美食',
      question: 'What food could you eat every week, and why?',
      icon: Icons.restaurant_rounded,
    ),
    (
      title: '世界美食',
      question: 'What food from another country would you like to try?',
      icon: Icons.ramen_dining_rounded,
    ),
    (
      title: '甜点',
      question: 'What dessert would you pick to celebrate a special day?',
      icon: Icons.icecream_rounded,
    ),
    (
      title: '自己做饭',
      question: 'What simple meal can you make at home?',
      icon: Icons.soup_kitchen_rounded,
    ),
  ],
  '旅行': [
    (
      title: '理想假期',
      question: 'If you could take a trip anywhere, where would you go first?',
      icon: Icons.flight_takeoff_rounded,
    ),
    (
      title: '家乡向导',
      question:
          'Where would you take a friend on their first visit to your hometown?',
      icon: Icons.map_rounded,
    ),
    (
      title: '海边还是山里',
      question:
          'Would you rather spend a weekend by the sea or in the mountains, and why?',
      icon: Icons.landscape_rounded,
    ),
    (
      title: '旅行回忆',
      question: 'What is one thing you still remember from a trip?',
      icon: Icons.camera_enhance_rounded,
    ),
  ],
  '人物': [
    (
      title: '我的朋友',
      question: 'What do you like doing with a good friend?',
      icon: Icons.people_alt_rounded,
    ),
    (
      title: '我敬佩的人',
      question: 'Who do you look up to, and what have you learned from them?',
      icon: Icons.stars_rounded,
    ),
    (
      title: '喜欢的角色',
      question:
          'Which character from a book or movie would you like to meet, and why?',
      icon: Icons.theater_comedy_rounded,
    ),
    (
      title: '有趣的老师',
      question:
          'What is one thing a teacher did that made learning fun for you?',
      icon: Icons.school_rounded,
    ),
  ],
  '爱好': [
    (
      title: '空闲时间',
      question:
          'What do you enjoy doing when you have an afternoon to yourself?',
      icon: Icons.palette_rounded,
    ),
    (
      title: '喜欢的运动',
      question:
          'Which sport do you enjoy playing or watching, and what makes it fun?',
      icon: Icons.sports_basketball_rounded,
    ),
    (
      title: '歌单推荐',
      question: 'What kind of music do you listen to when you want to relax?',
      icon: Icons.headphones_rounded,
    ),
    (
      title: '想学的新技能',
      question: 'What new skill would you like to learn this year?',
      icon: Icons.lightbulb_outline_rounded,
    ),
  ],
  '个人经历': [
    (
      title: '今天的小事',
      question: 'What was the best part of your day today?',
      icon: Icons.sunny,
    ),
    (
      title: '值得骄傲的事',
      question: 'What is something you did recently that made you proud?',
      icon: Icons.emoji_events_rounded,
    ),
    (
      title: '第一次尝试',
      question: 'Tell me about a time you tried something new. How did it go?',
      icon: Icons.explore_rounded,
    ),
    (
      title: '周末计划',
      question: 'What are you looking forward to doing this weekend?',
      icon: Icons.calendar_month_rounded,
    ),
  ],
};

FreeChatTopic randomFreeChatTopic({String? excludingQuestion}) {
  final items = _topics.values
      .expand((group) => group)
      .where((topic) => topic.question != excludingQuestion)
      .toList();
  return items[Random().nextInt(items.length)];
}

Future<FreeChatTopic?> pickFreeChatTopic(BuildContext context) =>
    showModalBottomSheet<FreeChatTopic>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _TopicPicker(),
    );

class _TopicPicker extends StatefulWidget {
  const _TopicPicker();
  @override
  State<_TopicPicker> createState() => _TopicPickerState();
}

class _TopicPickerState extends State<_TopicPicker> {
  String _category = _topics.keys.first;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: FractionallySizedBox(
      heightFactor: .72,
      child: Column(
        children: [
          Text('选择话题', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final category in _topics.keys)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(category),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: GridView.count(
              key: ValueKey(_category),
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              childAspectRatio: 1.25,
              children: [
                for (final topic in _topics[_category]!)
                  Card(
                    color: AppColors.primarySoft,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.pop(context, topic),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              topic.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Icon(
                                topic.icon,
                                size: 32,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
