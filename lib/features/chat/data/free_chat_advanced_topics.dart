part of 'free_chat_topics.dart';

const _advancedTopics = <FreeChatTopicCategory, List<FreeChatTopic>>{
  FreeChatTopicCategory.university: [
    (
      title: '大学课程怎么选',
      question:
          'How would you choose between a demanding course outside your major and a safer option in your field?',
      artwork: 'advanced-school-1',
    ),
    (
      title: '研究设计的局限',
      question:
          'How would you explain a study’s biggest limitation without overstating or dismissing its findings?',
      artwork: 'advanced-school-2',
    ),
    (
      title: '研讨会提问',
      question:
          'How would you ask a speaker to clarify a claim that seems stronger than the evidence they showed?',
      artwork: 'advanced-school-3',
    ),
  ],
  FreeChatTopicCategory.career: [
    (
      title: '两份实习怎么选',
      question:
          'Would you choose a higher-paid internship or one with better mentorship? What would change your mind?',
      artwork: 'advanced-curated-1',
    ),
    (
      title: '项目做不完怎么谈',
      question:
          'How would you negotiate a smaller first release if a client insists on keeping the original deadline?',
      artwork: 'advanced-curated-3',
    ),
    (
      title: '面试讲项目',
      question:
          'How would you explain your role in a successful project without taking credit for the whole team?',
      artwork: 'advanced-communication-1',
    ),
    (
      title: '穿衣规范要多严格',
      question:
          'How would you argue for a dress code that respects both workplace expectations and personal choice?',
      artwork: 'advanced-weather-2',
    ),
  ],
  FreeChatTopicCategory.evidence: [
    (
      title: '摘要里怎样写结果',
      question:
          'How would you summarize a promising result without overlooking its uncertainty or the limits of the sample?',
      artwork: 'advanced-curated-2',
    ),
    (
      title: '问卷有偏差吗',
      question:
          'A campus survey was answered mainly by commuters. What conclusions can you reasonably draw from it?',
      artwork: 'advanced-observations-1',
    ),
    (
      title: '两个指标冲突',
      question:
          'What would you investigate if user satisfaction rose while more users stopped using the app?',
      artwork: 'advanced-observations-2',
    ),
    (
      title: '因果与相关',
      question:
          'If students who attend study groups get higher grades, what would you need to know before calling it a causal effect?',
      artwork: 'advanced-observations-3',
    ),
    (
      title: '说清不确定性',
      question:
          'How would you present a forecast to a team that needs to make a decision even though the estimates are uncertain?',
      artwork: 'advanced-daily-2',
    ),
  ],
  FreeChatTopicCategory.digitalEthics: [
    (
      title: '公开研究的边界',
      question:
          'How would you decide what to publish when open access benefits researchers but could compromise participants’ privacy?',
      artwork: 'advanced-curated-4',
    ),
    (
      title: '课堂里的 AI',
      question:
          'Where would you draw the line between AI assistance and academic misconduct?',
      artwork: 'advanced-technology-1',
    ),
    (
      title: '是否可以默认收集数据',
      question:
          'When should a campus app ask students to opt in to data collection rather than let them opt out?',
      artwork: 'advanced-technology-2',
    ),
    (
      title: '算法推荐负责到哪儿',
      question:
          'When should a platform change a recommendation feature that boosts engagement but narrows what users see?',
      artwork: 'advanced-technology-3',
    ),
  ],
  FreeChatTopicCategory.publicIssues: [
    (
      title: '为谁增加绿地',
      question:
          'How should a city choose between planting trees in a busy district and adding a park in an underserved area?',
      artwork: 'advanced-nature-1',
    ),
    (
      title: '免费公共交通',
      question:
          'Should a city make buses free if it has to reduce their frequency to pay for it?',
      artwork: 'advanced-travel-2',
    ),
    (
      title: '无障碍出行',
      question:
          'Which accessibility improvements should a transport service fund first, and how would you measure the impact?',
      artwork: 'advanced-travel-3',
    ),
    (
      title: '极端天气下的安排',
      question:
          'When would you cancel a campus event because of a weather forecast that is still uncertain?',
      artwork: 'advanced-weather-1',
    ),
    (
      title: '城市如何应对酷暑',
      question:
          'Which heat action should a city fund first, and what evidence would guide your choice?',
      artwork: 'advanced-weather-3',
    ),
  ],
  FreeChatTopicCategory.communication: [
    (
      title: '向团队解释延期',
      question:
          'How would you explain a delay to people who depend on your project and propose a revised timeline?',
      artwork: 'advanced-communication-2',
    ),
    (
      title: '如何做让步',
      question:
          'What concession would you offer first in a negotiation if you needed to protect both schedule and quality?',
      artwork: 'advanced-communication-3',
    ),
    (
      title: '不同意见怎么谈',
      question:
          'How would you set a boundary with a close friend while keeping the conversation constructive?',
      artwork: 'advanced-family-1',
    ),
    (
      title: '直接还是委婉',
      question:
          'How would you adjust feedback for a teammate who interprets direct comments as disrespectful?',
      artwork: 'advanced-family-2',
    ),
  ],
  FreeChatTopicCategory.food: [
    (
      title: '校园餐厅如何定价',
      question:
          'How should a campus café price healthier meals if ingredients cost more and students have tight budgets?',
      artwork: 'advanced-food-1',
    ),
    (
      title: '减少食物浪费',
      question:
          'How would you reduce food waste in a dining hall without making portions too small?',
      artwork: 'advanced-food-2',
    ),
    (
      title: '换掉售罄的选择',
      question:
          'How would you negotiate a replacement if your preferred meal was unavailable and you had a dietary restriction?',
      artwork: 'advanced-food-3',
    ),
  ],
  FreeChatTopicCategory.daily: [
    (
      title: '管理高压的一周',
      question:
          'How would you balance a deadline with your need for rest when your team is counting on you?',
      artwork: 'advanced-daily-1',
    ),
    (
      title: '建立长期习惯',
      question:
          'Which evidence would convince you that a new habit improved your well-being over time?',
      artwork: 'advanced-daily-3',
    ),
    (
      title: '分摊公共开支',
      question:
          'How would you negotiate shared apartment expenses when roommates have very different incomes?',
      artwork: 'advanced-family-3',
    ),
    (
      title: '周末出游的取舍',
      question:
          'How would you persuade a friend to change your weekend plans if bad weather limits your options?',
      artwork: 'advanced-travel-1',
    ),
  ],
  FreeChatTopicCategory.nature: [
    (
      title: '人与野生动物',
      question:
          'How should a park balance wildlife protection with public access when the two goals conflict?',
      artwork: 'advanced-nature-2',
    ),
    (
      title: '生态修复取舍',
      question:
          'How would you choose between restoring one large habitat and connecting several small habitats?',
      artwork: 'advanced-nature-3',
    ),
  ],
  FreeChatTopicCategory.sports: [
    (
      title: '大学体育预算',
      question:
          'How would you allocate a limited sports budget between competitive teams and recreation for all students?',
      artwork: 'advanced-sports-1',
    ),
    (
      title: '游戏里的公平规则',
      question:
          'How would you design a competitive game rule that rewards skill without discouraging new players?',
      artwork: 'advanced-sports-2',
    ),
    (
      title: '队伍分工',
      question:
          'How would you resolve a dispute over who should lead a team when experience and availability point to different people?',
      artwork: 'advanced-sports-3',
    ),
  ],
  FreeChatTopicCategory.culture: [
    (
      title: '保留文化特色',
      question:
          'Should a museum use local terms in English exhibits, and when would you add a plain-language explanation?',
      artwork: 'advanced-culture-1',
    ),
    (
      title: '跨文化团队开会',
      question:
          'How would you lead a meeting where some people prefer to speak up and others prefer to write?',
      artwork: 'advanced-culture-2',
    ),
    (
      title: '公众意见不一致',
      question:
          'How should a university weigh a vocal minority’s concerns against a majority vote?',
      artwork: 'advanced-culture-3',
    ),
  ],
};
