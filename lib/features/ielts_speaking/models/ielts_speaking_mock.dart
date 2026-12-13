enum IeltsSpeakingPart {
  introduction('Part 1', '日常问答'),
  longTurn('Part 2', '题卡陈述'),
  discussion('Part 3', '深入讨论');

  const IeltsSpeakingPart(this.label, this.description);

  final String label;
  final String description;
}

class IeltsSpeakingMock {
  const IeltsSpeakingMock({
    required this.id,
    required this.title,
    required this.part1,
    required this.cue,
    required this.bullets,
    required this.part3,
  });

  factory IeltsSpeakingMock.fromJson(Map<String, dynamic> json) {
    List<String> list(String key) =>
        List<String>.unmodifiable((json[key] as List<dynamic>).cast<String>());
    return IeltsSpeakingMock(
      id: json['id'] as String,
      title: json['title'] as String,
      part1: list('part1'),
      cue: json['cue'] as String,
      bullets: list('bullets'),
      part3: list('part3'),
    );
  }

  final String id;
  final String title;
  final List<String> part1;
  final String cue;
  final List<String> bullets;
  final List<String> part3;

  List<String> questions(IeltsSpeakingPart part) => switch (part) {
    IeltsSpeakingPart.introduction => part1,
    IeltsSpeakingPart.longTurn => [cue],
    IeltsSpeakingPart.discussion => part3,
  };
}

class IeltsSpeakingAttempt {
  IeltsSpeakingAttempt(this.mock);

  final IeltsSpeakingMock mock;
  final _answers = <(IeltsSpeakingPart, int), ({String text, bool typed})>{};
  IeltsSpeakingPart part = IeltsSpeakingPart.introduction;
  int questionIndex = 0;
  bool finished = false;
  bool singlePart = false;

  String get question => mock.questions(part)[questionIndex];
  int get questionCount => mock.questions(part).length;
  String get questionId => '${part.index}-$questionIndex';
  bool get hasAnswers => _answers.isNotEmpty;
  List<Map<String, dynamic>> get reportAnswers => singlePart
      ? answers.where((answer) => answer['part'] == part.index + 1).toList()
      : answers;

  List<Map<String, dynamic>> get answers => [
    for (final part in IeltsSpeakingPart.values)
      for (var index = 0; index < mock.questions(part).length; index++)
        if (_answers[(part, index)] case final answer?)
          {
            'part': part.index + 1,
            'question': mock.questions(part)[index],
            'answer': answer.text,
            if (answer.typed) 'input': 'text',
          },
  ];

  void selectPart(IeltsSpeakingPart selected) {
    singlePart = true;
    part = selected;
    final questions = mock.questions(selected);
    questionIndex = 0;
    while (questionIndex < questions.length &&
        _answers.containsKey((selected, questionIndex))) {
      questionIndex++;
    }
    if (questionIndex == questions.length) questionIndex = 0;
    finished = false;
  }

  void submit(String answer, {bool typed = false}) {
    if (finished || answer.trim().isEmpty) return;
    _answers[(part, questionIndex)] = (text: answer.trim(), typed: typed);
    if (questionIndex + 1 < questionCount) {
      questionIndex++;
    } else if (singlePart || part == IeltsSpeakingPart.discussion) {
      finished = true;
    } else {
      part = IeltsSpeakingPart.values[part.index + 1];
      questionIndex = 0;
    }
  }
}
