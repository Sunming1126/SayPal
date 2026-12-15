part of 'ielts_speaking_mock.dart';

/// An examiner turn keeps its bank index even when the wording changes or a
/// follow-up is inserted. Main-question IDs also identify older saved drafts.
class _SpeakingTurn {
  _SpeakingTurn(this.part, this.index, this.question, {this.depth = 0});

  final IeltsSpeakingPart part;
  final int index;
  final int depth;
  String question;
  String draft = '';
  String? answer;
  bool typed = false;
  int? seconds;
  int examSeconds = 0;

  String get id => '${part.index}-$index${depth == 0 ? '' : '-f$depth'}';

  void restore(Map answers, Map drafts) {
    final row = answers[id];
    final savedDraft = drafts[id];
    if (row is Map &&
        row['text'] is String &&
        (row['text'] as String).trim().isNotEmpty) {
      answer = row['text'] as String;
      typed = row['typed'] == true;
      if (row['seconds'] case final int duration) {
        seconds = duration < 0 ? 0 : duration;
      }
      // Older sessions only tracked study time, including pauses and retries.
      // Applying a new time limit to that total can strand an unsent draft.
      final elapsed = row['examSeconds'];
      examSeconds = elapsed is int && elapsed > 0 ? elapsed : 0;
    } else if (savedDraft is String && savedDraft.trim().isNotEmpty) {
      draft = savedDraft;
    }
  }
}

/// A learner may practise a single part, then resume the whole mock without
/// repeating questions or counting the same speech twice.
class IeltsSpeakingAttempt {
  IeltsSpeakingAttempt(this.mock) {
    for (final selected in IeltsSpeakingPart.values) {
      _turns[selected] = _bankTurns(selected);
    }
  }

  static const partLimitSeconds = 300;
  static const followUpReserveSeconds = 15;

  static int _depthLimit(IeltsSpeakingPart part) =>
      part == IeltsSpeakingPart.discussion ? 2 : 1;

  static int _partFollowUpLimit(IeltsSpeakingPart part) => switch (part) {
    IeltsSpeakingPart.introduction => 4,
    IeltsSpeakingPart.longTurn => 1,
    IeltsSpeakingPart.discussion => 7,
  };

  final IeltsSpeakingMock mock;
  final _turns = <IeltsSpeakingPart, List<_SpeakingTurn>>{};
  IeltsSpeakingPart part = IeltsSpeakingPart.introduction;
  int _cursor = 0;
  bool finished = false;
  bool singlePart = false;
  bool prepared = false;

  List<_SpeakingTurn> _bankTurns(IeltsSpeakingPart selected) => [
    for (final (index, question) in mock.questions(selected).indexed)
      _SpeakingTurn(selected, index, question),
  ];

  Iterable<IeltsSpeakingPart> get _parts =>
      singlePart ? [part] : IeltsSpeakingPart.values;
  Iterable<_SpeakingTurn> get _allTurns => _turns.values.expand((rows) => rows);
  Iterable<_SpeakingTurn> get _scopeTurns =>
      _parts.expand((selected) => _turns[selected]!);
  List<_SpeakingTurn> get _currentPart => _turns[part]!;
  _SpeakingTurn get _current => _currentPart[_cursor];

  String get question => _current.question;
  int get questionIndex => _current.index;
  int get questionCount => mock.questions(part).length;
  String get questionId => _current.id;
  bool get hasAnswers => _allTurns.any((turn) => turn.answer != null);
  bool get hasDraft => _allTurns.any((turn) => turn.draft.isNotEmpty);
  String get draft => _current.draft;
  String get scope => singlePart ? part.label : '整套模拟';
  bool get isFollowUp => _current.depth > 0;
  int get followUpCount => _current.depth;
  String get mainQuestion => _currentPart[_cursor - followUpCount].question;
  String get nextMainQuestion => !finished && questionIndex + 1 < questionCount
      ? mock.questions(part)[questionIndex + 1]
      : '';
  String get part2Answer {
    if (part == IeltsSpeakingPart.introduction ||
        (singlePart && part != IeltsSpeakingPart.longTurn)) {
      return '';
    }
    return _turns[IeltsSpeakingPart.longTurn]!.first.answer ?? '';
  }

  int get partElapsedSeconds =>
      _currentPart.fold(0, (sum, turn) => sum + turn.examSeconds);
  Duration get recordingLimit {
    if (part == IeltsSpeakingPart.longTurn) {
      return Duration(seconds: isFollowUp ? 30 : 120);
    }
    return Duration(
      seconds: (partLimitSeconds - partElapsedSeconds).clamp(1, 60),
    );
  }

  bool get _timedOut =>
      part != IeltsSpeakingPart.longTurn &&
      partElapsedSeconds >= partLimitSeconds;
  bool get canFollowUp =>
      !finished &&
      followUpCount < _depthLimit(part) &&
      _currentPart.length - questionCount < _partFollowUpLimit(part) &&
      (part == IeltsSpeakingPart.longTurn ||
          partLimitSeconds - partElapsedSeconds >= followUpReserveSeconds);

  void setDraft(String text) {
    if (!finished) _current.draft = text.trim().isEmpty ? '' : text;
  }

  List<Map<String, dynamic>> _report(Iterable<_SpeakingTurn> turns) => [
    for (final turn in turns)
      if (turn.answer != null)
        {
          'part': turn.part.index + 1,
          'question': turn.question,
          if (turn.depth > 0) 'followUp': true,
          if (turn.part == IeltsSpeakingPart.longTurn && turn.depth == 0)
            'cue': mock.bullets.join('\n'),
          'answer': turn.answer,
          if (turn.typed) 'input': 'text',
        },
  ];

  List<Map<String, dynamic>> get reportAnswers => _report(_scopeTurns);
  List<Map<String, dynamic>> get answers => _report(_allTurns);

  String get examinerDialogue => _dialogue(_currentPart);
  String get hintDialogue => _dialogue(
    _scopeTurns.where((turn) => turn.part.index <= part.index),
    hint: true,
  );

  // Keep the latest exchanges, preserving whole Unicode code points even
  // when the final prompt is close to the endpoint's character limit.
  String _dialogue(Iterable<_SpeakingTurn> turns, {bool hint = false}) {
    final recent = <String>[];
    var remaining = 2500;
    for (final turn in turns.toList().reversed) {
      if (turn.answer == null) continue;
      final answer = hint
          ? String.fromCharCodes(turn.answer!.runes.take(640))
          : turn.answer!;
      final row = 'Examiner: ${turn.question}\nLearner: $answer';
      final runes = row.runes.take(remaining).toList();
      recent.add(String.fromCharCodes(runes));
      remaining -= runes.length + 1;
      if (remaining <= 0 || (hint && recent.length == 3)) break;
    }
    return recent.reversed.join('\n');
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
      _turns[selected] = _bankTurns(selected);
      if (selected == IeltsSpeakingPart.longTurn) prepared = false;
    }
    _resume();
  }

  void _resume() {
    for (final selected in _parts) {
      part = selected;
      final next = _currentPart.indexWhere((turn) => turn.answer == null);
      if (next != -1 && !_timedOut) {
        _cursor = next;
        finished = false;
        return;
      }
      _cursor = _currentPart.lastIndexWhere((turn) => turn.answer != null);
    }
    finished = true;
  }

  void submit(
    String answer, {
    bool typed = false,
    int seconds = 0,
    String? followUp,
    String? nextQuestion,
    int? examSeconds,
  }) {
    if (finished || answer.trim().isEmpty) return;
    final elapsed = examSeconds ?? seconds;
    _current
      ..draft = ''
      ..answer = answer.trim()
      ..typed = typed
      ..seconds = seconds < 0 ? 0 : seconds
      ..examSeconds = elapsed < 0 ? 0 : elapsed;

    // Check the reserve again after counting the newly submitted answer.
    final extra = followUp?.trim() ?? '';
    final reworded = nextQuestion?.trim() ?? '';
    if (extra.isNotEmpty && canFollowUp) {
      _currentPart.insert(
        _cursor + 1,
        _SpeakingTurn(part, questionIndex, extra, depth: followUpCount + 1),
      );
    } else if (!_timedOut &&
        reworded.isNotEmpty &&
        nextMainQuestion.isNotEmpty) {
      final next = _currentPart[_cursor + 1];
      if (next.depth == 0 && next.answer == null && next.draft.isEmpty) {
        next.question = reworded;
      }
    }
    _resume();
  }

  ({int seconds, int speakingTurns})? takeStatistics() {
    if (!finished) return null;
    var seconds = 0;
    var speakingTurns = 0;
    var changed = false;
    for (final turn in _scopeTurns) {
      if (turn.seconds == null) continue;
      changed = true;
      seconds += turn.seconds!;
      if (!turn.typed) speakingTurns++;
      turn.seconds = null;
    }
    return changed ? (seconds: seconds, speakingTurns: speakingTurns) : null;
  }

  Map<String, dynamic> toJson() => {
    if (singlePart) 'single': part.index,
    'prepared': prepared,
    'drafts': {
      for (final turn in _allTurns)
        if (turn.draft.isNotEmpty) turn.id: turn.draft,
    },
    'prompts': {
      for (final turn in _allTurns)
        if (turn.depth > 0 ||
            turn.question != mock.questions(turn.part)[turn.index])
          turn.id: turn.question,
    },
    'answers': {
      for (final turn in _allTurns)
        if (turn.answer != null)
          turn.id: {
            'text': turn.answer,
            'typed': turn.typed,
            'seconds': turn.seconds,
            'examSeconds': turn.examSeconds,
          },
    },
  };

  factory IeltsSpeakingAttempt.restore(IeltsSpeakingMock mock, Map data) {
    final attempt = IeltsSpeakingAttempt(mock);
    final answers = data['answers'] is Map ? data['answers'] as Map : const {};
    final drafts = data['drafts'] is Map ? data['drafts'] as Map : const {};
    final prompts = data['prompts'] is Map ? data['prompts'] as Map : const {};
    for (final part in IeltsSpeakingPart.values) {
      final restored = <_SpeakingTurn>[];
      var budget = _partFollowUpLimit(part);
      for (final main in attempt._turns[part]!) {
        final wording = prompts[main.id];
        if (main.index > 0 && wording is String && wording.trim().isNotEmpty) {
          main.question = wording;
        }
        main.restore(answers, drafts);
        restored.add(main);
        // Only restore a follow-up after an answered parent. Ignore orphaned
        // or out-of-range IDs from damaged or stale progress.
        for (var depth = 1; depth <= _depthLimit(part) && budget > 0; depth++) {
          if (restored.last.answer == null) break;
          final turn = _SpeakingTurn(part, main.index, '', depth: depth);
          final prompt = prompts[turn.id];
          if (prompt is! String || prompt.trim().isEmpty) break;
          turn.question = prompt;
          turn.restore(answers, drafts);
          restored.add(turn);
          budget--;
        }
      }
      attempt._turns[part] = restored;
    }
    attempt.prepared =
        data['prepared'] == true ||
        attempt._turns[IeltsSpeakingPart.longTurn]!.first.draft.isNotEmpty;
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
