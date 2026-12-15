import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/voice_chat_providers.dart';
import '../../realtime/voice/rtc_voice_transport.dart';
import '../models/ielts_speaking_mock.dart';

final ieltsExaminerProvider = Provider<IeltsExaminer>(
  (ref) => IeltsExaminer(ref.watch(rtcVoiceSessionApiProvider)),
);

class ExaminerDecision {
  const ExaminerDecision({
    this.followUp,
    this.nextQuestion,
    this.offline = false,
  });

  final String? followUp;
  final String? nextQuestion;
  final bool offline;
}

/// The examiner can insert one question or reword the next bank item. Only the
/// attempt moves the cursor, enforces time limits and changes parts.
class IeltsExaminer {
  IeltsExaminer(this._api);
  final RtcVoiceSessionApi _api;
  static final _question = RegExp(r"^[a-zA-Z][a-zA-Z0-9 ,’'\-–—]*\?$");

  static String _limit(String text, int length) =>
      String.fromCharCodes(text.runes.take(length));

  Future<ExaminerDecision> decide(
    IeltsSpeakingAttempt attempt,
    String answer, {
    required int elapsedSeconds,
  }) async {
    final part = attempt.part;
    final remaining =
        IeltsSpeakingAttempt.partLimitSeconds -
        attempt.partElapsedSeconds -
        elapsedSeconds;
    final timed = part != IeltsSpeakingPart.longTurn;
    final canFollowUp =
        attempt.canFollowUp &&
        (!timed || remaining >= IeltsSpeakingAttempt.followUpReserveSeconds);
    final next = attempt.nextMainQuestion;
    if (attempt.finished ||
        (timed && remaining <= 0) ||
        (!canFollowUp && next.isEmpty)) {
      return const ExaminerDecision();
    }
    final current = attempt.question;
    final main = attempt.mainQuestion;
    final mock = attempt.mock;
    final cue = part == IeltsSpeakingPart.introduction
        ? ''
        : [mock.cue, ...mock.bullets].join('\n');
    try {
      final result = await _api.post('ielts/speaking/examiner', {
        'part': part.index + 1,
        'question': _limit(current, 600),
        'mainQuestion': _limit(main, 600),
        'answer': _limit(answer, 4000),
        'followUpCount': attempt.followUpCount,
        'canFollowUp': canFollowUp,
        'nextQuestion': _limit(next, 600),
        'dialogue': attempt.examinerDialogue,
        'cue': _limit(cue, 1200),
        'part2Answer': part == IeltsSpeakingPart.discussion
            ? _limit(attempt.part2Answer, 2000)
            : '',
      }, timeout: const Duration(seconds: 8));
      final action = result['action'];
      final raw = result['question'];
      if (raw is! String) throw const FormatException();
      final text = raw.trim();
      if (action == 'next' && text.isEmpty) return const ExaminerDecision();
      if (text.length > 240 ||
          !_question.hasMatch(text) ||
          text.toLowerCase() == current.toLowerCase() ||
          text.toLowerCase() == main.toLowerCase()) {
        throw const FormatException();
      }
      if (action == 'follow_up' && canFollowUp && text != next) {
        return ExaminerDecision(followUp: text);
      }
      if (action == 'next' && next.isNotEmpty) {
        return ExaminerDecision(nextQuestion: text);
      }
      throw const FormatException();
    } on Exception {
      // A missing route on an older server, invalid output or a timeout must
      // never discard the learner's answer or block the remainder of the mock.
      return const ExaminerDecision(offline: true);
    }
  }
}
