import '../../learning_mode/models/learning_mode.dart';

part 'tutoring_catalog_lessons.dart';
part 'tutoring_guided_lessons.dart';

class TutoringTheme {
  const TutoringTheme(
    this.id,
    this.title,
    this.subtitle,
    this.color,
    this._featuredLessons,
  );

  final String id;
  final String title;
  final String subtitle;
  final int color;
  final List<TutoringLesson> _featuredLessons;

  List<TutoringLesson> get videoLessons => [
    ..._featuredLessons,
    ...?_additionalTutoringLessons[id],
  ];

  List<TutoringLesson> get lessons => [
    ..._featuredLessons,
    ...?_guidedLessons[id],
    ...?_additionalTutoringLessons[id],
  ];

  String get artwork => 'assets/images/tutoring/theme-$id.webp';
  String get route => '/scenario/tutoring/$id';
}

class TutoringLesson {
  const TutoringLesson(
    this.id,
    this.title,
    this.englishTitle,
    this.topicId, {
    this.chapter = 1,
    this.difficulty = 1,
    this.videoCover = false,
    this.standaloneVideo = false,
  }) : guide = null;

  const TutoringLesson.guided(
    this.id,
    this.title,
    this.englishTitle,
    TutoringGuide course,
  ) : guide = course,
      chapter = 0,
      topicId = '',
      difficulty = 0,
      videoCover = false,
      standaloneVideo = false;

  final TutoringGuide? guide;

  final String id;
  final String title;
  final String englishTitle;
  final String topicId;
  final int chapter;
  final int difficulty;
  final bool videoCover;
  final bool standaloneVideo;

  LearningMode get learningMode =>
      guide?.level ??
      (difficulty <= 2 ? LearningMode.beginner : LearningMode.intermediate);

  String get artwork => guide != null
      ? 'assets/images/topics/${guide!.artwork}.webp'
      : videoCover
      ? 'assets/images/tutoring/cover-$id.jpg'
      : 'assets/images/tutoring/lesson-$id.webp';
  String get chapterId => 'chapter_0$chapter';
  String get unitId => 'unit_0$chapter';
  bool get hasOriginalVideo =>
      guide == null && !standaloneVideo && chapter == 1;
  String get videoId => switch (id) {
    _ when guide != null => throw StateError('Guided lessons have no video'),
    'snake-and-rat' => 'clever-rat',
    'teachers-office' => id,
    _ when standaloneVideo => id,
    _ => 'lesson-${topicId.padLeft(3, '0')}',
  };
}

bool isStandaloneTutoringVideo(String? id) => _additionalTutoringLessons.values
    .expand((items) => items)
    .any((lesson) => lesson.standaloneVideo && lesson.id == id);

const tutoringThemes = [
  TutoringTheme('campus', '校园与学习', '练习聊学校里的事', 0xFFE5EBFB, [
    TutoringLesson('my-school', '我的学校', 'My School', '2'),
    TutoringLesson(
      'teachers-office',
      '寻找教师办公室',
      "Looking for the Teachers’ Office",
      'teachers office dialogue',
      chapter: 3,
      difficulty: 3,
    ),
  ]),
  TutoringTheme('arts', '兴趣与文艺', '用英语聊爱好、讲故事', 0xFFF0E6FA, [
    TutoringLesson('drawing', '画画', 'My Favorite Hobby: Drawing', '82'),
    TutoringLesson(
      'snake-and-rat',
      '笨蛇和聪明的老鼠',
      'The Silly Snake and the Clever Rat',
      'snake and rat story',
      chapter: 2,
      difficulty: 2,
    ),
  ]),
  TutoringTheme('life', '日常生活与人际', '聊聊家人和日常生活', 0xFFE4F1E6, [
    TutoringLesson('my-daily-life', '我的日常生活', 'My Daily Life', '6'),
    TutoringLesson('my-bedroom', '我的卧室', 'My Bedroom', '3'),
  ]),
  TutoringTheme('outings', '出行与节日', '聊旅行计划和节日习俗', 0xFFF8E7DC, [
    TutoringLesson('weekend-trip', '周末旅行', 'My Weekend Trip', '40'),
    TutoringLesson('dragon-boat', '端午节', 'Dragon Boat Festival', '84'),
  ]),
  TutoringTheme('food', '饮食与健康', '聊聊喜欢吃什么', 0xFFFBE8E7, [
    TutoringLesson('dumplings', '我喜欢吃饺子', 'My Favorite Food: Dumplings', '39'),
    TutoringLesson('breakfast', '我的早餐', 'My Morning Breakfast', '55'),
  ]),
  TutoringTheme('nature', '动物与自然', '认识宠物和野生动物', 0xFFE4EFDA, [
    TutoringLesson('pet-dog', '我的宠物狗', 'My Pet Dog', '5'),
    TutoringLesson('panda', '我喜欢的大熊猫', 'My Favorite Animal: Panda', '28'),
  ]),
  TutoringTheme('technology', '科技与环保', '聊生活里的科技和环保', 0xFFE2EEFA, [
    TutoringLesson(
      'artificial-intelligence',
      '人工智能',
      'Artificial Intelligence',
      '71',
    ),
    TutoringLesson('recycling', '垃圾分类', 'Waste Classification', '81'),
  ]),
  TutoringTheme('sports', '运动与锻炼', '用英语聊喜欢的运动', 0xFFFAE9D8, [
    TutoringLesson('basketball', '篮球', 'My Favorite Sport: Basketball', '12'),
    TutoringLesson('swimming', '游泳', 'My Favorite Sport: Swimming', '58'),
  ]),
];
