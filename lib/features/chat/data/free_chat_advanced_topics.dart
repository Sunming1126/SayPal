part of 'free_chat_topics.dart';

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
    (
      title: '免费公共交通',
      question:
          'Should a city make buses free if it has to reduce their frequency to pay for it?',
      icon: Icons.directions_bus_outlined,
    ),
    (
      title: '公众意见不一致',
      question:
          'How should a university weigh a vocal minority’s concerns against a majority vote?',
      icon: Icons.record_voice_over_outlined,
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
    (
      title: '向团队解释延期',
      question:
          'How would you explain a delay to people who depend on your project and propose a revised timeline?',
      icon: Icons.schedule,
    ),
    (
      title: '给方案提反馈',
      question:
          'How would you challenge a teammate’s proposal in a way that keeps them engaged?',
      icon: Icons.feedback_outlined,
    ),
  ],
  '大学与科研': [
    (
      title: '大学课程怎么选',
      question:
          'How would you choose between a demanding course outside your major and a safer option in your field?',
      icon: Icons.school_rounded,
    ),
    (
      title: '研究设计的局限',
      question:
          'How would you explain a study’s biggest limitation without overstating or dismissing its findings?',
      icon: Icons.science_outlined,
    ),
    (
      title: '分配实验资源',
      question:
          'Should a lab spend its remaining budget on a larger sample or a better measurement tool? Why?',
      icon: Icons.science_outlined,
    ),
    (
      title: '研讨会提问',
      question:
          'How would you ask a speaker to clarify a claim that seems stronger than the evidence they showed?',
      icon: Icons.question_answer_outlined,
    ),
  ],
  '实习与职业': [
    (
      title: '面试讲项目',
      question:
          'How would you explain your role in a successful project without taking credit for the whole team?',
      icon: Icons.work_outline,
    ),
    (
      title: '两份实习怎么选',
      question:
          'Would you choose a higher-paid internship or one that offers better mentorship? What would change your mind?',
      icon: Icons.balance_outlined,
    ),
    (
      title: '对齐工作预期',
      question:
          'How would you clarify what success looks like in your first month at a new job?',
      icon: Icons.task_alt,
    ),
    (
      title: '沟通绩效反馈',
      question:
          'How would you respond to vague critical feedback and turn it into a concrete development plan?',
      icon: Icons.feedback_outlined,
    ),
  ],
  '科技与伦理': [
    (
      title: '是否可以默认收集数据',
      question:
          'When should a campus app ask students to opt in to data collection rather than let them opt out?',
      icon: Icons.privacy_tip_outlined,
    ),
    (
      title: '算法推荐负责到哪儿',
      question:
          'When should a platform change a recommendation feature that boosts engagement but narrows what users see?',
      icon: Icons.smartphone,
    ),
    (
      title: '设定工具边界',
      question:
          'Which decisions should stay with a human when a tool can automate parts of the process?',
      icon: Icons.smart_toy_outlined,
    ),
    (
      title: '开源与责任',
      question:
          'What should an open-source team do when a tool has valuable uses but can also be misused?',
      icon: Icons.code,
    ),
  ],
  '社会与公共空间': [
    (
      title: '夜间图书馆',
      question:
          'How would you decide whether to extend library hours when staffing is limited?',
      icon: Icons.local_library_outlined,
    ),
    (
      title: '为谁增加绿地',
      question:
          'How should a city choose between planting trees in a busy district and adding a park in an underserved area?',
      icon: Icons.park_outlined,
    ),
    (
      title: '无障碍预算',
      question:
          'Which accessibility improvements should a campus fund first, and what evidence would guide the choice?',
      icon: Icons.accessible_forward,
    ),
    (
      title: '减少活动浪费',
      question:
          'How would you design a low-waste campus event without raising costs for students?',
      icon: Icons.eco_outlined,
    ),
  ],
  '商务与协商': [
    (
      title: '调整交付范围',
      question:
          'How would you negotiate a smaller first release when a client insists on the original date?',
      icon: Icons.handshake_outlined,
    ),
    (
      title: '解释涨价',
      question:
          'How would you explain a price increase to customers while acknowledging the alternatives they have?',
      icon: Icons.payments_outlined,
    ),
    (
      title: '把模糊要求讲清楚',
      question:
          'What would you ask a client who wants a product to feel more premium but cannot define what that means?',
      icon: Icons.chat_bubble_outline,
    ),
    (
      title: '如何做让步',
      question:
          'What concession would you offer first in a negotiation if you needed to protect both schedule and quality?',
      icon: Icons.balance_outlined,
    ),
  ],
  '文化与跨文化': [
    (
      title: '直接还是委婉',
      question:
          'How would you adjust feedback for a teammate who interprets direct comments as disrespectful?',
      icon: Icons.language,
    ),
    (
      title: '节日怎么解释',
      question:
          'How would you describe a tradition to someone unfamiliar with it without making it sound exotic or universal?',
      icon: Icons.festival_outlined,
    ),
    (
      title: '保留文化特色',
      question:
          'Should a museum use local terms in English exhibits, and when would you add a plain-language explanation?',
      icon: Icons.museum_outlined,
    ),
    (
      title: '跨文化团队开会',
      question:
          'How would you lead a meeting where some people prefer to speak up and others prefer to write?',
      icon: Icons.groups_outlined,
    ),
  ],
  '数据与证据': [
    (
      title: '问卷有偏差吗',
      question:
          'A campus survey was answered mainly by commuters. What conclusions can you reasonably draw from it?',
      icon: Icons.bar_chart,
    ),
    (
      title: '两个指标冲突',
      question:
          'What would you investigate if user satisfaction rose while more users stopped using the app?',
      icon: Icons.query_stats,
    ),
    (
      title: '因果与相关',
      question:
          'If students who attend study groups get higher grades, what would you need to know before calling it a causal effect?',
      icon: Icons.science_outlined,
    ),
    (
      title: '说清不确定性',
      question:
          'How would you present a forecast to a team that needs to make a decision even though the estimates are uncertain?',
      icon: Icons.analytics_outlined,
    ),
  ],
};
