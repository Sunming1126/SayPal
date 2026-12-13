import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/features/ielts_speaking/data/ielts_speaking_bank.dart';
import 'package:saypal/features/ielts_speaking/models/ielts_speaking_mock.dart';
import 'package:saypal/features/realtime/voice/device_english_speech.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<IeltsSpeakingMock> bank;
  setUpAll(() async {
    bank = decodeIeltsSpeakingBank(
      await rootBundle.loadString(ieltsSpeakingBankAsset),
    );
  });

  test('device speech uses English and skips superseded questions', () async {
    const channel = MethodChannel('flutter_tts');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return 1;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final player = DeviceEnglishSpeech();
    expect(await player.speak('Old question', isCurrent: () => false), isFalse);
    expect(await player.speak('New question', isCurrent: () => true), isTrue);
    expect(
      calls
          .where((call) => call.method == 'speak')
          .map((call) => call.arguments),
      ['New question'],
    );
    expect(
      calls
          .where((call) => call.method == 'setLanguage')
          .map((call) => call.arguments),
      everyElement('en-US'),
    );
    await player.stop();
    expect(calls.last.method, 'stop');
  });

  test('all imported mocks have complete and usable parts', () {
    expect(bank.length, 108);
    expect(bank.map((mock) => mock.id).toSet().length, bank.length);
    for (final mock in bank) {
      expect(mock.bullets, isNotEmpty);
      for (final part in IeltsSpeakingPart.values) {
        final questions = mock.questions(part);
        expect(questions, isNotEmpty);
        expect(
          questions.every(
            (question) => question.isNotEmpty && question.length <= 500,
          ),
          isTrue,
        );
      }
    }
  });

  test('default mock walks the bank in Part 1 to Part 3 order', () {
    final attempt = IeltsSpeakingAttempt(bank.first);
    for (final part in IeltsSpeakingPart.values) {
      for (final question in bank.first.questions(part)) {
        expect(attempt.part, part);
        expect(attempt.question, question);
        attempt.submit('My answer');
      }
    }
    expect(attempt.finished, isTrue);
    expect(attempt.answers.map((answer) => answer['part']).toSet(), {1, 2, 3});
  });

  test('selecting a Part preserves earlier answers and stops at its end', () {
    final attempt = IeltsSpeakingAttempt(bank.first)..submit('First answer');
    attempt.selectPart(IeltsSpeakingPart.longTurn);
    attempt.submit('A long answer');
    expect(attempt.finished, isTrue);
    expect(attempt.answers.map((answer) => answer['part']), [1, 2]);
    expect(attempt.reportAnswers.map((answer) => answer['part']), [2]);
    attempt.selectPart(IeltsSpeakingPart.introduction);
    expect(attempt.finished, isFalse);
    expect(attempt.questionIndex, 1);
  });
}
