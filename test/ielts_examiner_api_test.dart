import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saypal/features/ielts_speaking/data/ielts_examiner.dart';
import 'package:saypal/features/ielts_speaking/data/ielts_speaking_api.dart';
import 'package:saypal/features/ielts_speaking/models/ielts_speaking_mock.dart';
import 'package:saypal/features/realtime/voice/rtc_voice_transport.dart';

const _mock = IeltsSpeakingMock(
  id: 'technology',
  title: 'Technology',
  part1: [
    'Do you work or are you studying?',
    'How many days a week does that take up?',
  ],
  cue: 'Describe a tool you use at work.',
  bullets: ['What it is', 'How it helps you'],
  part3: ['Should companies pay for equipment?'],
);

void main() {
  late RtcVoiceSessionApi api;
  late IeltsExaminer examiner;
  final requests = <Map<String, dynamic>>[];
  var reply = <String, dynamic>{};
  setUp(() {
    requests.clear();
    reply = {'action': 'next', 'question': ''};
    api = RtcVoiceSessionApi(
      'https://example.test',
      client: MockClient((request) async {
        requests.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(jsonEncode(reply), 200);
      }),
    );
    examiner = IeltsExaminer(api);
  });
  tearDown(() => api.close());

  test(
    'reserve and end of section include the answer just submitted',
    () async {
      final attempt = IeltsSpeakingAttempt(_mock);
      await examiner.decide(attempt, 'I study.', elapsedSeconds: 285);
      expect(requests.single['canFollowUp'], isTrue);
      await examiner.decide(attempt, 'I study.', elapsedSeconds: 286);
      expect(requests.last['canFollowUp'], isFalse);
      expect(requests.last['nextQuestion'], _mock.part1.last);
      final end = await examiner.decide(
        attempt,
        'I study.',
        elapsedSeconds: 300,
      );
      expect(end.offline, isFalse);
      expect(requests, hasLength(2));
      attempt.selectPart(IeltsSpeakingPart.longTurn);
      attempt.submit('I use a tablet.', followUp: 'How often do you use it?');
      await examiner.decide(attempt, 'Every day.', elapsedSeconds: 8);
      expect(requests, hasLength(2));
    },
  );

  test(
    'only the current answer and bounded relevant context are sent',
    () async {
      final attempt = IeltsSpeakingAttempt(_mock)
        ..submit('I work.', examSeconds: 300)
        ..submit('🎤' * 2200);
      await examiner.decide(attempt, '🎵' * 4100, elapsedSeconds: 42);
      final body = requests.single;
      expect((body['answer'] as String).runes.length, 4000);
      expect((body['part2Answer'] as String).runes.length, 2000);
      expect(body['dialogue'], isEmpty);
      expect(body['cue'], contains('How it helps you'));
      expect(body['nextQuestion'], isEmpty);
      expect(body, isNot(contains('pcm')));
    },
  );

  test(
    'invalid decisions never replace or advance the current question',
    () async {
      final attempt = IeltsSpeakingAttempt(_mock);
      for (final invalid in [
        {'action': 'unknown', 'question': 'What is that?'},
        {'action': 'follow_up', 'question': null},
        {'action': 'follow_up', 'question': _mock.part1.first},
        {'action': 'follow_up', 'question': 'What? Why?'},
        {'action': 'follow_up', 'question': ''},
        {'action': 'next', 'question': 'A statement.'},
      ]) {
        reply = invalid;
        final decision = await examiner.decide(
          attempt,
          'Yes',
          elapsedSeconds: 5,
        );
        expect(decision.offline, isTrue);
        expect(decision.followUp, isNull);
        expect(decision.nextQuestion, isNull);
        expect(attempt.question, _mock.part1.first);
      }
    },
  );

  test('a full two-minute answer survives background compression', () async {
    final pcm = Uint8List(120 * 32000);
    pcm[0] = 37;
    pcm.last = 88;
    reply = {'text': 'My answer.'};
    expect(await IeltsSpeakingApi(api).transcribe(pcm), 'My answer.');
    final body = requests.single;
    expect(body.keys, ['pcmGzip']);
    final restored = gzip.decode(base64Decode(body['pcmGzip'] as String));
    expect(restored.length, pcm.length);
    expect(restored.first, 37);
    expect(restored.last, 88);
  });

  test('missing fields on success follow the normal retry path', () async {
    final speech = IeltsSpeakingApi(api);
    await expectLater(
      speech.transcribe(Uint8List(3200)),
      throwsFormatException,
    );
    await expectLater(speech.feedback([]), throwsFormatException);
    await expectLater(speech.translate('Why?'), throwsFormatException);
    await expectLater(speech.speak('Why?'), throwsFormatException);
  });
}
