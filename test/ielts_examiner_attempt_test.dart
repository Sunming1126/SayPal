import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/features/ielts_speaking/models/ielts_speaking_mock.dart';

const _mock = IeltsSpeakingMock(
  id: 'music',
  title: 'Music',
  part1: ['Do you study?', 'What subject?', 'What do you enjoy?', 'Q4', 'Q5'],
  cue: 'Describe a song.',
  bullets: ['where you heard it', 'why you remember it'],
  part3: ['Does music matter?', 'How has music changed?', 'Q3', 'Q4', 'Q5'],
);

const _one = IeltsSpeakingPart.introduction;
const _two = IeltsSpeakingPart.longTurn;
const _three = IeltsSpeakingPart.discussion;

IeltsSpeakingAttempt _restore(IeltsSpeakingAttempt attempt) =>
    IeltsSpeakingAttempt.restore(
      _mock,
      jsonDecode(jsonEncode(attempt.toJson())),
    );

void main() {
  test('follow-ups retain their anchor, wording and independent drafts', () {
    final attempt = IeltsSpeakingAttempt(_mock)
      ..selectPart(_three)
      ..submit('Yes.', nextQuestion: '  How has it changed here?  ');
    expect(attempt.question, 'How has it changed here?');
    expect(attempt.mainQuestion, attempt.question);
    expect(attempt.questionId, '2-1');
    expect(attempt.nextMainQuestion, 'Q3');
    attempt.submit('It is more diverse.', followUp: '  In what way?  ');
    final firstFollowUp = attempt.questionId;
    expect(firstFollowUp, startsWith('2-1-'));
    expect(attempt.isFollowUp, isTrue);
    expect(attempt.question, 'In what way?');
    expect(attempt.mainQuestion, 'How has it changed here?');
    expect(attempt.questionIndex, 1);
    expect(attempt.followUpCount, 1);
    expect(attempt.canFollowUp, isTrue);
    expect(attempt.nextMainQuestion, 'Q3');
    attempt
      ..submit('More genres.', followUp: 'Can you give an example?')
      ..setDraft('For example')
      ..selectFullMock()
      ..setDraft('I study');
    final restored = _restore(attempt);
    expect(restored.draft, 'I study');
    expect(restored.hintDialogue, isEmpty);
    restored.selectPart(_three);
    expect(restored.questionId, isNot(firstFollowUp));
    expect(restored.question, 'Can you give an example?');
    expect(restored.questionIndex, 1);
    expect(restored.draft, 'For example');
    expect(restored.followUpCount, 2);
    expect(restored.canFollowUp, isFalse);
    expect(
      restored.examinerDialogue,
      contains('In what way?\nLearner: More genres.'),
    );
    expect(restored.hintDialogue, contains('How has it changed here?'));
    restored.submit('Jazz.', typed: true, followUp: 'One more?');
    expect(restored.question, 'Q3');
    expect(restored.isFollowUp, isFalse);
    expect(restored.followUpCount, 0);
    expect(restored.draft, isEmpty);
    expect(restored.reportAnswers.map((row) => row['question']), [
      _mock.part3.first,
      'How has it changed here?',
      'In what way?',
      'Can you give an example?',
    ]);
    expect(restored.reportAnswers.last['input'], 'text');
    expect(restored.reportAnswers.last['followUp'], isTrue);
    expect(restored.reportAnswers.first.containsKey('followUp'), isFalse);
  });

  for (final (part, depth, limit) in [
    (_one, 1, 4),
    (_two, 1, 1),
    (_three, 2, 7),
  ]) {
    test('${part.label} enforces both follow-up budgets', () {
      var attempt = IeltsSpeakingAttempt(_mock)
        ..selectPart(part, confirmSingle: true);
      var extra = 0;
      final total = attempt.questionCount + limit;
      for (var i = 0; i < total; i++) {
        expect(attempt.finished, isFalse);
        expect(
          attempt.canFollowUp,
          attempt.followUpCount < depth && extra < limit,
        );
        attempt.submit('A$i', followUp: 'Why $i?');
        attempt = _restore(attempt);
        if (!attempt.finished && attempt.isFollowUp) extra++;
      }
      expect(attempt.finished, isTrue);
      expect(attempt.canFollowUp, isFalse);
      expect(extra, limit);
      expect(attempt.reportAnswers, hasLength(total));
    });
  }

  test('rewrites stay in the same part and cannot overwrite prior work', () {
    final attempt = IeltsSpeakingAttempt.restore(_mock, {
      'drafts': {'0-1': 'a draft'},
      'answers': {
        '0-2': {'text': 'an answer'},
      },
      'prompts': {'0-2-f1': 'A pending follow-up?'},
    })..submit('Yes.', nextQuestion: 'Should not change the draft question.');
    expect(attempt.question, _mock.part1[1]);
    expect(attempt.draft, 'a draft');
    attempt.submit(
      'Biology.',
      nextQuestion: 'Should not change the answered question.',
    );
    expect(attempt.question, 'A pending follow-up?');
    expect(attempt.mainQuestion, _mock.part1[2]);
    attempt.submit('My teacher.', nextQuestion: 'What was that like?');
    expect(attempt.question, 'What was that like?');
    attempt.submit('Fun.', nextQuestion: '  ', followUp: '  ');
    expect(attempt.question, 'Q5');
    expect(attempt.nextMainQuestion, isEmpty);
    attempt.submit('Fine.', nextQuestion: 'Replace the cue?');
    expect(attempt.question, _mock.cue);
    attempt.submit('A song.', nextQuestion: 'Replace Part 3?');
    expect(attempt.question, _mock.part3.first);
  });

  test('the follow-up reserve includes the answer being submitted', () {
    final attempt = IeltsSpeakingAttempt(_mock)
      ..submit('A', seconds: 3, examSeconds: 285, followUp: 'Why?');
    expect(attempt.question, 'Why?');
    attempt.submit('B', examSeconds: -5);
    expect(attempt.partElapsedSeconds, 285);
    expect(attempt.canFollowUp, isTrue);
    attempt.submit('C', seconds: 1, followUp: 'Too late?');
    expect(attempt.partElapsedSeconds, 286);
    expect(attempt.question, _mock.part1[2]);
    expect(attempt.canFollowUp, isFalse);
    attempt.submit('D', examSeconds: 14, followUp: 'Still too late?');
    expect(attempt.part, _two);
    expect(attempt.partElapsedSeconds, 0);
    expect(_restore(attempt).part, _two);
    attempt.selectPart(_one);
    expect(attempt.finished, isTrue);
    expect(attempt.partElapsedSeconds, 300);
    expect(attempt.takeStatistics(), (seconds: 4, speakingTurns: 4));
    final restored = _restore(attempt);
    expect(restored.takeStatistics(), isNull);
    expect(restored.partElapsedSeconds, 300);
    restored.selectFullMock();
    expect(restored.part, _two);
    restored.submit('My song.', examSeconds: 310, followUp: 'Is it popular?');
    expect(restored.part, _two);
    expect(restored.isFollowUp, isTrue);
    restored.submit('Yes.');
    expect(restored.part, _three);
    restored.submit('Yes.', seconds: 20, examSeconds: 301);
    expect(restored.finished, isTrue);
    expect(restored.takeStatistics(), (seconds: 20, speakingTurns: 3));
    expect(_restore(restored).finished, isTrue);
  });

  test('recording time matches the current turn and remaining part budget', () {
    final attempt = IeltsSpeakingAttempt(_mock);
    expect(attempt.recordingLimit.inSeconds, 60);
    attempt.submit('Yes.', examSeconds: 280, followUp: 'Why?');
    expect(attempt.recordingLimit.inSeconds, 20);
    attempt.submit('Because.', examSeconds: 19);
    expect(_restore(attempt).recordingLimit.inSeconds, 1);
    attempt.submit('Music.', examSeconds: 1);
    expect(attempt.part, _two);
    expect(attempt.recordingLimit.inSeconds, 120);
    attempt.submit('My song.', examSeconds: 120, followUp: 'Who sang it?');
    expect(_restore(attempt).recordingLimit.inSeconds, 30);
    attempt.submit('A friend.', examSeconds: 30);
    expect(attempt.part, _three);
    expect(attempt.recordingLimit.inSeconds, 60);
    attempt.submit('Yes.', examSeconds: 292);
    expect(_restore(attempt).recordingLimit.inSeconds, 8);
    attempt.submit('For example.', examSeconds: 8);
    expect(attempt.finished, isTrue);
    expect(attempt.recordingLimit.inSeconds, 1);
  });

  test('a single-part restart clears only that part and its timer', () {
    final attempt = IeltsSpeakingAttempt(_mock)
      ..submit('First.', seconds: 19, followUp: 'Why?')
      ..setDraft('Because')
      ..selectPart(_three)
      ..submit('Third.', seconds: 300)
      ..restart();
    expect(attempt.finished, isFalse);
    expect(attempt.partElapsedSeconds, 0);
    expect(attempt.question, _mock.part3.first);
    expect(attempt.reportAnswers, isEmpty);
    attempt.selectFullMock();
    expect(attempt.partElapsedSeconds, 19);
    expect(attempt.question, 'Why?');
    expect(attempt.draft, 'Because');
    attempt.restart();
    expect(attempt.partElapsedSeconds, 0);
    expect(attempt.question, _mock.part1.first);
    expect(attempt.isFollowUp, isFalse);
    expect(attempt.hasDraft, isFalse);
    expect(attempt.hasAnswers, isFalse);
  });

  test(
    'Part 2 cue and main answer are isolated from follow-ups and other scopes',
    () {
      final attempt = IeltsSpeakingAttempt(_mock)
        ..submit('My studies.', seconds: 300)
        ..submit(
          'My song.',
          typed: true,
          seconds: 93,
          followUp: 'Who sang it?',
        );
      expect(attempt.part2Answer, 'My song.');
      expect(attempt.examinerDialogue, isNot(contains('My studies.')));
      attempt.submit('A friend.', seconds: 7);
      expect(attempt.part, _three);
      expect(attempt.part2Answer, 'My song.');
      expect(attempt.examinerDialogue, isEmpty);
      attempt.selectPart(_three, confirmSingle: true);
      expect(attempt.part2Answer, isEmpty);
      expect(attempt.hintDialogue, isEmpty);
      attempt.selectPart(_two);
      expect(attempt.hintDialogue, isNot(contains('My studies.')));
      expect(attempt.reportAnswers.first['cue'], _mock.bullets.join('\n'));
      expect(attempt.reportAnswers.last.containsKey('cue'), isFalse);
      expect(attempt.reportAnswers.last['followUp'], isTrue);
      expect(attempt.takeStatistics(), (seconds: 100, speakingTurns: 1));
      final restored = _restore(attempt);
      expect(restored.partElapsedSeconds, 100);
      expect(restored.takeStatistics(), isNull);
      restored.selectPart(_one);
      expect(restored.part2Answer, isEmpty);
      restored.selectFullMock();
      restored.submit('Music matters.', seconds: 300);
      expect(restored.takeStatistics(), (seconds: 600, speakingTurns: 2));
    },
  );

  test('old snapshots restore and malformed orphan follow-ups are ignored', () {
    final attempt = IeltsSpeakingAttempt.restore(_mock, {
      'answers': {
        '0-0': {'text': 'An old answer.', 'seconds': 12},
        '0-1': {'text': 'Typed.', 'typed': true, 'seconds': null},
        '0-2-f1': {'text': 'Orphan'},
        '2-0': {'text': 'Later.', 'seconds': -3},
      },
      'drafts': {'0-2': 'A draft.', '0-8': 'Unknown', '0-2-f2': 'Bad'},
      'prompts': {'0-2-f1': 'Orphan?', '0-0-f2': 'Too deep?'},
    });
    expect(attempt.questionId, '0-2');
    expect(attempt.draft, 'A draft.');
    expect(attempt.partElapsedSeconds, 0);
    expect(attempt.answers, hasLength(3));
    expect(attempt.hintDialogue, isNot(contains('Later.')));
    attempt.submit('  ', followUp: 'Ignored?', seconds: 60);
    expect(attempt.draft, 'A draft.');
    expect(attempt.partElapsedSeconds, 0);
    attempt.selectPart(_three);
    expect(attempt.partElapsedSeconds, 0);
  });

  test('legacy study time cannot expire a part with an unsent draft', () {
    final attempt = IeltsSpeakingAttempt.restore(_mock, {
      'answers': {
        '0-0': {'text': 'Yes.', 'seconds': 245},
        '0-1': {'text': 'Music.', 'seconds': 86, 'typed': true},
      },
      'drafts': {'0-2': 'I enjoy playing the guitar'},
    });
    expect(attempt.part, _one);
    expect(attempt.questionIndex, 2);
    expect(attempt.draft, 'I enjoy playing the guitar');
    expect(attempt.partElapsedSeconds, 0);
    expect(attempt.canFollowUp, isTrue);
    attempt.selectPart(_one, confirmSingle: true);
    final restored = _restore(attempt);
    expect(restored.finished, isFalse);
    expect(restored.draft, 'I enjoy playing the guitar');
    restored.submit(restored.draft, typed: true, seconds: 4, examSeconds: 3);
    expect(restored.partElapsedSeconds, 3);
    expect(restored.questionIndex, 3);
    restored.submit('With friends.', seconds: 7);
    restored.submit('Every weekend.', seconds: 11);
    expect(restored.takeStatistics(), (seconds: 353, speakingTurns: 3));
    final completed = _restore(restored);
    expect(completed.takeStatistics(), isNull);
    expect(completed.partElapsedSeconds, 21);
  });

  test('recent dialogue is Unicode-safe and retains the latest exchange', () {
    final attempt = IeltsSpeakingAttempt(_mock)
      ..submit('🎶' * 3000)
      ..submit('Recent answer.', followUp: 'Explain?')
      ..submit('Most recent.');
    for (final text in [attempt.hintDialogue, attempt.examinerDialogue]) {
      expect(text.runes.length, lessThanOrEqualTo(2500));
      expect(text, endsWith('Examiner: Explain?\nLearner: Most recent.'));
      expect(utf8.decode(utf8.encode(text)), text);
    }
    expect(attempt.examinerDialogue.runes.length, 2500);
  });
}
