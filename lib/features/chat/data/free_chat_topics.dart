import 'package:flutter/material.dart';

import '../../learning_mode/models/learning_mode.dart';

typedef FreeChatTopic = ({String title, String question, IconData icon});

const _standardTopics = <String, List<FreeChatTopic>>{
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

Map<String, List<FreeChatTopic>> freeChatTopics(LearningMode? mode) =>
    switch (mode) {
      LearningMode.beginner => _beginnerTopics,
      LearningMode.advanced => _advancedTopics,
      LearningMode.intermediate || null => _standardTopics,
    };

const _beginnerTopics = <String, List<FreeChatTopic>>{
  '美食': [
    (
      title: '我喜欢的水果',
      question: 'Apples or bananas?',
      icon: Icons.restaurant_rounded,
    ),
    (
      title: '喝点什么',
      question: 'Milk or water?',
      icon: Icons.local_drink_outlined,
    ),
  ],
  '生活': [
    (
      title: '我的玩具',
      question: 'What color is your toy?',
      icon: Icons.toys_outlined,
    ),
    (title: '周末去哪儿', question: 'Park or zoo?', icon: Icons.park_outlined),
  ],
  '动物': [
    (
      title: '我喜欢的动物',
      question: 'Do you like pandas?',
      icon: Icons.pets_rounded,
    ),
    (
      title: '猜猜我是谁',
      question: 'What animal says meow?',
      icon: Icons.psychology_outlined,
    ),
  ],
};

const _advancedTopics = <String, List<FreeChatTopic>>{
  '观点与讨论': [
    (
      title: '课堂里的 AI',
      question:
          'Where would you draw the line between AI assistance and academic misconduct?',
      icon: Icons.school_rounded,
    ),
    (
      title: '周末出游的取舍',
      question:
          'How would you persuade a friend to change your weekend plans if bad weather limits your options?',
      icon: Icons.calendar_month_rounded,
    ),
  ],
  '项目与沟通': [
    (
      title: '项目优先级',
      question:
          'What would you cut first if your project budget fell by half, and why?',
      icon: Icons.work_outline,
    ),
    (
      title: '团队分歧',
      question:
          'How would you help two project partners reach agreement when they disagree about the evidence?',
      icon: Icons.people_alt_rounded,
    ),
  ],
};
