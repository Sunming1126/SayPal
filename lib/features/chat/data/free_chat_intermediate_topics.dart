part of 'free_chat_topics.dart';

const _intermediateTopics = <String, List<FreeChatTopic>>{
  ..._standardTopics,
  '校园与学习': [
    (
      title: '推荐一个社团',
      question:
          'Which school club would you recommend to a new student, and why?',
      icon: Icons.school_rounded,
    ),
    (
      title: '备考计划',
      question:
          'How would you plan one week of revision for a difficult subject?',
      icon: Icons.calendar_month_rounded,
    ),
    (
      title: '小组作业分工',
      question: 'How would you divide the work in a group assignment?',
      icon: Icons.groups_outlined,
    ),
    (
      title: '改进课堂活动',
      question: 'Which classroom activity helps you learn best, and why?',
      icon: Icons.lightbulb_outline_rounded,
    ),
  ],
  '科技与媒体': [
    (
      title: '手机该放哪儿',
      question:
          'Should students keep their phones in their bags during class? Why?',
      icon: Icons.phone_android,
    ),
    (
      title: '挑选学习软件',
      question: 'How would you choose between two apps for studying English?',
      icon: Icons.smartphone,
    ),
    (
      title: '发现假消息',
      question: 'What would you check before sharing a surprising post?',
      icon: Icons.search_rounded,
    ),
    (
      title: '建立屏幕习惯',
      question:
          'How would you reduce screen time without giving up the apps you need?',
      icon: Icons.schedule,
    ),
  ],
  '健康与习惯': [
    (
      title: '忙碌的一周',
      question: 'What would you change this week to get more sleep?',
      icon: Icons.bedtime_outlined,
    ),
    (
      title: '选择一项运动',
      question: 'Which sport is easier to keep doing after school, and why?',
      icon: Icons.sports_basketball_rounded,
    ),
    (
      title: '我的早餐改造',
      question: 'How would you make a quick breakfast more filling?',
      icon: Icons.restaurant_rounded,
    ),
    (
      title: '考试前紧张',
      question:
          'What would you say to a friend who feels nervous before a test?',
      icon: Icons.favorite_border,
    ),
  ],
  '合作与选择': [
    (
      title: '办一场班级活动',
      question: 'Would you organize a sports day or a talent show, and why?',
      icon: Icons.event_outlined,
    ),
    (
      title: '朋友的不同意见',
      question:
          'How would you respond if a friend disagreed with your weekend plan?',
      icon: Icons.people_alt_rounded,
    ),
    (
      title: '学校环保行动',
      question:
          'What one change would reduce waste at school, and how would you start?',
      icon: Icons.eco_outlined,
    ),
    (
      title: '志愿服务',
      question:
          'Which local volunteer activity would you try, and what could you contribute?',
      icon: Icons.volunteer_activism_outlined,
    ),
  ],
};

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
