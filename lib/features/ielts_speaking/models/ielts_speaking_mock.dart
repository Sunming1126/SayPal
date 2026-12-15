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

/// Answer order is independent of practice order. A learner may practise one
/// part, then resume the whole mock without repeating those questions.
class IeltsSpeakingAttempt {
  IeltsSpeakingAttempt(this.mock);

  final IeltsSpeakingMock mock;
  final _answers = <String, ({String text, bool typed, int? seconds})>{};
  final _drafts = <String, String>{};
  IeltsSpeakingPart part = IeltsSpeakingPart.introduction;
  int questionIndex = 0;
  bool finished = false;
  bool singlePart = false;
  bool prepared = false;

  String get question => mock.questions(part)[questionIndex];
  int get questionCount => mock.questions(part).length;
  String get questionId => '${part.index}-$questionIndex';
  bool get hasAnswers => _answers.isNotEmpty;
  bool get hasDraft => _drafts.isNotEmpty;
  String get draft => _drafts[questionId] ?? '';
  String get scope => singlePart ? part.label : '整套模拟';
  Iterable<IeltsSpeakingPart> get _parts =>
      singlePart ? [part] : IeltsSpeakingPart.values;

  void setDraft(String text) {
    if (finished) return;
    if (text.trim().isEmpty) {
      _drafts.remove(questionId);
    } else {
      _drafts[questionId] = text;
    }
  }

  List<Map<String, dynamic>> get reportAnswers => singlePart
      ? answers.where((answer) => answer['part'] == part.index + 1).toList()
      : answers;

  List<Map<String, dynamic>> get answers => [
    for (final part in IeltsSpeakingPart.values)
      for (var index = 0; index < mock.questions(part).length; index++)
        if (_answers['${part.index}-$index'] case final answer?)
          {
            'part': part.index + 1,
            'question': mock.questions(part)[index],
            if (part == IeltsSpeakingPart.longTurn)
              'cue': mock.bullets.join('\n'),
            'answer': answer.text,
            if (answer.typed) 'input': 'text',
          },
  ];

  /// Include the preceding turns for questions like "How much time does that
  /// take?". Bound by Unicode code points to keep a valid UTF-8 request.
  String get hintDialogue {
    final previous = answers.where((item) => item['part'] <= part.index + 1);
    final turns = previous.toList().reversed.take(3).toList().reversed;
    final context = turns
        .map((item) {
          final answer = String.fromCharCodes(
            (item['answer'] as String).runes.take(640),
          );
          return 'Examiner: ${item['question']}\nLearner: $answer';
        })
        .join('\n');
    return String.fromCharCodes(context.runes.take(2500));
  }

  void selectPart(IeltsSpeakingPart selected, {bool confirmSingle = false}) {
    if (selected == part && !confirmSingle) return;
    singlePart = true;
    part = selected;
    _resume();
  }

  void selectFullMock() {
    singlePart = false;
    _resume();
  }

  void restart() {
    for (final selected in _parts) {
      final prefix = '${selected.index}-';
      _answers.removeWhere((key, _) => key.startsWith(prefix));
      _drafts.removeWhere((key, _) => key.startsWith(prefix));
      if (selected == IeltsSpeakingPart.longTurn) prepared = false;
    }
    _resume();
  }

  void _resume() {
    for (final selected in _parts) {
      part = selected;
      for (var index = 0; index < questionCount; index++) {
        questionIndex = index;
        if (!_answers.containsKey(questionId)) {
          finished = false;
          return;
        }
      }
    }
    finished = true;
  }

  void submit(String answer, {bool typed = false, int seconds = 0}) {
    if (finished || answer.trim().isEmpty) return;
    _drafts.remove(questionId);
    _answers[questionId] = (
      text: answer.trim(),
      typed: typed,
      seconds: seconds,
    );
    _resume();
  }

  /// A retry of a report or resuming a completed single part in a full mock
  /// must not count the same speaking turns twice.
  ({int seconds, int speakingTurns})? takeStatistics() {
    if (!finished) return null;
    var seconds = 0;
    var speakingTurns = 0;
    var changed = false;
    for (final selected in _parts) {
      for (var index = 0; index < mock.questions(selected).length; index++) {
        final key = '${selected.index}-$index';
        final answer = _answers[key];
        if (answer == null || answer.seconds == null) continue;
        changed = true;
        seconds += answer.seconds!;
        if (!answer.typed) speakingTurns++;
        _answers[key] = (text: answer.text, typed: answer.typed, seconds: null);
      }
    }
    return changed ? (seconds: seconds, speakingTurns: speakingTurns) : null;
  }

  Map<String, dynamic> toJson() => {
    if (singlePart) 'single': part.index,
    'prepared': prepared,
    'drafts': Map.of(_drafts),
    'answers': {
      for (final entry in _answers.entries)
        entry.key: {
          'text': entry.value.text,
          'typed': entry.value.typed,
          'seconds': entry.value.seconds,
        },
    },
  };

  factory IeltsSpeakingAttempt.restore(IeltsSpeakingMock mock, Map data) {
    final attempt = IeltsSpeakingAttempt(mock);
    final answers = data['answers'];
    final drafts = data['drafts'];
    for (final part in IeltsSpeakingPart.values) {
      for (var i = 0; i < mock.questions(part).length; i++) {
        final key = '${part.index}-$i';
        final row = answers is Map ? answers[key] : null;
        final draft = drafts is Map ? drafts[key] : null;
        if (row is Map &&
            row['text'] is String &&
            (row['text'] as String).trim().isNotEmpty) {
          attempt._answers[key] = (
            text: row['text'] as String,
            typed: row['typed'] == true,
            seconds: row['seconds'] is int ? row['seconds'] as int : null,
          );
        } else if (draft is String && draft.trim().isNotEmpty) {
          attempt._drafts[key] = draft;
        }
      }
    }
    attempt.prepared =
        data['prepared'] == true || attempt._drafts.containsKey('1-0');
    final single = data['single'];
    if (single is int &&
        single >= 0 &&
        single < IeltsSpeakingPart.values.length) {
      attempt.selectPart(IeltsSpeakingPart.values[single], confirmSingle: true);
    } else {
      attempt.selectFullMock();
    }
    return attempt;
  }
}
