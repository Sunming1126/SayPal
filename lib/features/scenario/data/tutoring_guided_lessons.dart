part of 'tutoring_catalog.dart';

/// Speaking workshops have their own lesson, scaffold and teaching objectives.
/// They use the existing voice classroom without requesting a video chapter.
class TutoringGuide {
  const TutoringGuide(
    this.level,
    this.artwork,
    this.opening,
    this.starter,
    this.goals,
  );

  final LearningMode level;
  final String artwork;
  final String opening;
  final String starter;
  final List<String> goals;
}

const _guidedLessons = <String, List<TutoringLesson>>{
  'campus': [
    TutoringLesson.guided(
      'coach-revision',
      '一周复习计划',
      'Plan a Week of Revision',
      TutoringGuide(
        LearningMode.intermediate,
        'intermediate-school-2',
        'Which subject would you revise first this week, and why?',
        'I’ll start with … because …',
        ['说出一门要复习的科目', '用 because 解释先学它的理由', '用时间词安排两个复习步骤'],
      ),
    ),
    TutoringLesson.guided(
      'coach-seminar',
      '研讨会追问',
      'Question a Research Claim',
      TutoringGuide(
        LearningMode.advanced,
        'advanced-school-3',
        'A study of one class claims that group work helps every student. What would you ask the speaker?',
        'How far can we generalize from …?',
        ['礼貌复述研究结论', '指出样本范围的限制', '提出能验证结论的追问'],
      ),
    ),
  ],
  'arts': [
    TutoringLesson.guided(
      'coach-character',
      '推荐故事人物',
      'Introduce a Character',
      TutoringGuide(
        LearningMode.intermediate,
        'intermediate-culture-2',
        'Which character would you invite to a school event?',
        'What I like about this character is …',
        ['介绍人物和作品', '用一个情节说明性格', '解释邀请这个人物的理由'],
      ),
    ),
    TutoringLesson.guided(
      'coach-museum',
      '展览里的文化词',
      'Translate a Museum Label',
      TutoringGuide(
        LearningMode.advanced,
        'advanced-culture-1',
        'A museum needs an English label for a local festival. Would you keep its original name?',
        'Keeping the original term would …, provided that …',
        ['说明读者可能遇到的障碍', '比较音译和意译的得失', '给出一句适合展签的英文'],
      ),
    ),
  ],
  'life': [
    TutoringLesson.guided(
      'coach-misunderstanding',
      '澄清同学间的误会',
      'Clear Up a Misunderstanding',
      TutoringGuide(
        LearningMode.intermediate,
        'intermediate-communication-3',
        'A friend thinks you ignored their message. How would you start the conversation?',
        'I’m sorry I missed … What I meant was …',
        ['先回应对方的感受', '用过去时解释发生了什么', '提出一个补救办法'],
      ),
    ),
    TutoringLesson.guided(
      'coach-flatmates',
      '合租开支协商',
      'Negotiate Shared Expenses',
      TutoringGuide(
        LearningMode.advanced,
        'advanced-family-3',
        'Two flatmates have very different budgets. What would be a fair way to split shared costs?',
        'A fair starting point might be …',
        ['提出一条分摊原则', '用例子解释公平性', '回应反对意见并提出折中方案'],
      ),
    ),
  ],
  'outings': [
    TutoringLesson.guided(
      'coach-itinerary',
      '给来访同学当向导',
      'Plan a Day Out',
      TutoringGuide(
        LearningMode.intermediate,
        'intermediate-travel-2',
        'A visiting student has just one day in your town. Where would you take them first?',
        'We could start at … and then …',
        ['介绍一个值得去的地点', '用顺序词规划路线', '说明下雨时的备选安排'],
      ),
    ),
    TutoringLesson.guided(
      'coach-transit',
      '公共交通听证会',
      'Make a Transit Proposal',
      TutoringGuide(
        LearningMode.advanced,
        'advanced-travel-2',
        'Would you support free buses if the service became less frequent?',
        'The benefit of … has to be weighed against …',
        ['清楚表明立场', '比较费用和等待时间的影响', '提出一项可检验的改进建议'],
      ),
    ),
  ],
  'food': [
    TutoringLesson.guided(
      'coach-breakfast',
      '改造上学日早餐',
      'Build a Better Breakfast',
      TutoringGuide(
        LearningMode.intermediate,
        'intermediate-food-3',
        'What would you change about breakfast on a busy school morning?',
        'Instead of …, I could …',
        ['说出平时常吃的早餐', '比较两个方便的选择', '解释一个具体的改变'],
      ),
    ),
    TutoringLesson.guided(
      'coach-portions',
      '食堂减浪费提案',
      'Cut Dining Hall Waste',
      TutoringGuide(
        LearningMode.advanced,
        'advanced-food-2',
        'Your dining hall wants to cut food waste without leaving students hungry. What would you test first?',
        'We could run a pilot to see whether …',
        ['说明浪费出现在哪个环节', '设计一种低成本试行办法', '选择指标并解释可能的副作用'],
      ),
    ),
  ],
  'nature': [
    TutoringLesson.guided(
      'coach-waste',
      '校园减塑行动',
      'Reduce Plastic at School',
      TutoringGuide(
        LearningMode.intermediate,
        'intermediate-nature-3',
        'Where do you see the most plastic waste at school?',
        'We could use … instead of …',
        ['说出常见的塑料废弃物', '提出一种替代方案', '用 if 说明可能的效果'],
      ),
    ),
    TutoringLesson.guided(
      'coach-habitat',
      '保护区开放讨论',
      'Balance Access and Conservation',
      TutoringGuide(
        LearningMode.advanced,
        'advanced-nature-2',
        'How much access should visitors have to a park during nesting season?',
        'I’d support limited access as long as …',
        ['明确要保护的对象', '比较两种开放政策', '提出限制条件和复查办法'],
      ),
    ),
  ],
  'technology': [
    TutoringLesson.guided(
      'coach-source',
      '转发前先核实',
      'Check a Story Before Sharing',
      TutoringGuide(
        LearningMode.intermediate,
        'intermediate-technology-3',
        'A surprising story appears in your class chat. How would you check it?',
        'Before I share it, I’ll check …',
        ['复述一条虚构消息', '说明如何核对来源和日期', '礼貌提醒同学先别转发'],
      ),
    ),
    TutoringLesson.guided(
      'coach-ai-coursework',
      '课堂 AI 使用边界',
      'Define Responsible AI Use',
      TutoringGuide(
        LearningMode.advanced,
        'advanced-technology-1',
        'What kind of AI help should a university allow on a writing assignment?',
        'I would draw the line at …',
        ['区分语言润色和代写', '用一个边界案例解释观点', '拟定一条能执行的披露规则'],
      ),
    ),
  ],
  'sports': [
    TutoringLesson.guided(
      'coach-sports-day',
      '班级活动怎么选',
      'Choose a Class Event',
      TutoringGuide(
        LearningMode.intermediate,
        'intermediate-sports-3',
        'Would you choose a sports day or a talent show for your class?',
        'I’d rather … because …',
        ['明确想选哪种活动', '用比较级说明好处', '提出让更多同学参加的办法'],
      ),
    ),
    TutoringLesson.guided(
      'coach-funding',
      '大学体育经费分配',
      'Allocate a Sports Budget',
      TutoringGuide(
        LearningMode.advanced,
        'advanced-sports-1',
        'A university can fund a new team or longer gym hours. Which would you prioritize?',
        'I’d prioritize … on the grounds that …',
        ['提出经费分配的标准', '比较两类学生的需求', '回应质疑并解释如何评估成效'],
      ),
    ),
  ],
};
