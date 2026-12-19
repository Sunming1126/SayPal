import 'package:saypal/features/realtime/voice/voice_conversation_providers.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saypal/app/voice_chat_providers.dart';
import 'package:saypal/core/services/local_store.dart';
import 'package:saypal/core/services/practice_storage_scope.dart';
import 'package:saypal/features/chat/widgets/chat_composer.dart';
import 'package:saypal/features/chat/widgets/chat_message_bubble.dart';
import 'package:saypal/features/ielts_speaking/models/ielts_speaking_mock.dart';
import 'package:saypal/features/ielts_speaking/pages/ielts_speaking_practice_page.dart';
import 'package:saypal/features/ielts_speaking/widgets/ielts_speaking_controls.dart';
import 'package:saypal/features/realtime/voice/rtc_voice_transport.dart';

const _paper = IeltsSpeakingMock(
  id: 'examiner_music',
  title: 'Live music',
  part1: ['Do you work or study?', 'How many hours a week do you spend on it?'],
  cue: 'Describe a musical performance you enjoyed.',
  bullets: ['where it took place', 'why it was memorable'],
  part3: [
    'Why do people go to live performances?',
    'Should cities pay for public concerts?',
  ],
);

const _clarification = 'Do you mean that you work, or that you are a student?';
const _personalized = 'How many hours a week do you spend studying biology?';
const _roundingOff = 'Would you go back to hear that band again?';
const _mainStatement =
    'I heard a jazz band in the park last summer. The drummer invited a '
    'child to play along, which made the performance feel very personal.';
const _shortReply = 'Definitely, especially if they play outdoors again.';

void main() {
  testWidgets(
    'a clarification survives reopening and leads to the next main question',
    (tester) async {
      final page = _ExaminerPage(tester);
      await page.open();
      page.expectQuestion(_paper.part1.first);
      await page.answer('Yes.');

      final first = page.requests.single;
      expect(first['part'], 1);
      expect(first['answer'], 'Yes.');
      expect(first['question'], _paper.part1.first);
      expect(first['mainQuestion'], _paper.part1.first);
      expect(first['nextQuestion'], _paper.part1.last);
      expect(first['followUpCount'], 0);
      expect(first['canFollowUp'], isTrue);
      page.expectQuestion(_clarification);
      expect(page.questions, isNot(contains(_paper.part1.last)));

      // Recreate the entire provider tree. Only the learner's local store and
      // the mock HTTP server survive the transition.
      await page.reopen();
      page.expectQuestion(_clarification);
      expect(page.questions, [_paper.part1.first, _clarification]);
      expect(page.requests, hasLength(1));
      await page.tap(find.byKey(const ValueKey('chat-hint-button')));
      expect(page.hints.single['question'], _clarification);
      expect(jsonEncode(page.hints.single['dialogue']), contains('Yes.'));
      Navigator.of(tester.element(find.byType(BottomSheet))).pop();
      await tester.pumpAndSettle();

      const clarificationAnswer = 'I study biology at university.';
      await page.answer(clarificationAnswer);
      final followUp = page.requests.last;
      expect(followUp['question'], _clarification);
      expect(followUp['mainQuestion'], _paper.part1.first);
      expect(followUp['answer'], clarificationAnswer);
      expect(followUp['followUpCount'], 1);
      expect(followUp['nextQuestion'], _paper.part1.last);
      expect(jsonEncode(followUp['dialogue']), contains('Yes.'));
      page.expectQuestion(_personalized);
      expect(page.questions, [
        _paper.part1.first,
        _clarification,
        _personalized,
      ]);
      expect(page.reports, isEmpty);
    },
  );

  testWidgets(
    'an examiner outage keeps the answer and the next turn can ask a follow-up',
    (tester) async {
      final page = _ExaminerPage(tester);
      const firstAnswer = 'I work at a bookshop.';
      const hours = 'About twenty.';
      const followUp = 'Are those hours spread across the week?';
      page.replies.addAll([
        Future.value(http.Response('{}', 503)),
        Future.value(
          http.Response(
            jsonEncode({'action': 'follow_up', 'question': followUp}),
            200,
          ),
        ),
      ]);
      await page.open();
      await page.answer(firstAnswer);
      expect(find.textContaining('按题库继续'), findsOneWidget);
      page.expectQuestion(_paper.part1.last);
      expect(page.answers, [firstAnswer]);
      expect(page.requests, hasLength(1));

      await page.answer(hours);
      expect(page.requests, hasLength(2));
      expect(page.requests.last['question'], _paper.part1.last);
      expect(jsonEncode(page.requests.last['dialogue']), contains(firstAnswer));
      page.expectQuestion(followUp);
      expect(page.answers, [firstAnswer, hours]);
      await page.reopen();
      page.expectQuestion(followUp);
      expect(page.answers, [firstAnswer, hours]);
      expect(page.requests, hasLength(2));
    },
  );

  testWidgets(
    'leaving mid-request restores the draft and discards a late decision',
    (tester) async {
      final page = _ExaminerPage(tester);
      final delayed = Completer<http.Response>();
      page.replies.add(delayed.future);
      await page.open();
      await page.answer('Yes.', waitForExaminer: false);
      expect(page.requests.single['answer'], 'Yes.');
      expect(delayed.isCompleted, isFalse);

      await page.reopen();
      page.expectQuestion(_paper.part1.first);
      expect(page.answers, isEmpty);
      final input = tester.widget<TextField>(find.byType(TextField));
      expect(input.controller!.text, 'Yes.');
      expect(page.requests, hasLength(1));

      // Submit a different answer in the new session before the old HTTP
      // response arrives, then check both the mounted UI and the saved state.
      const corrected = 'I study history at university.';
      await page.answer(corrected);
      page.expectQuestion(_paper.part1.last);
      expect(page.requests.last['answer'], corrected);
      delayed.complete(
        http.Response(
          jsonEncode({'action': 'follow_up', 'question': _clarification}),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(page.questions, _paper.part1);
      expect(page.answers, [corrected]);
      await page.reopen();
      expect(page.questions, _paper.part1);
      expect(page.answers, [corrected]);
      expect(page.requests, hasLength(2));
      expect(page.reports, isEmpty);
    },
  );

  testWidgets(
    'Part 2 rounds off without a new cue and Part 3 receives the main statement',
    (tester) async {
      final page = _ExaminerPage(tester);
      await page.open();
      const occupation = 'I work at a bookshop near the station.';
      const hours = 'I work about thirty hours a week.';
      await page.answer(occupation);
      page.expectQuestion(_paper.part1.last);
      await page.answer(hours);
      page.expectQuestion(_paper.cue);
      expect(find.byType(IeltsCueCard), findsOneWidget);
      expect(find.byType(IeltsTurnTimer), findsOneWidget);
      await page.tap(
        find.descendant(
          of: find.byType(IeltsTurnTimer),
          matching: find.byType(TextButton),
        ),
      );
      await page.answer(_mainStatement);
      final longTurn = page.requests.last;
      expect(longTurn['part'], 2);
      expect(longTurn['question'], _paper.cue);
      expect(longTurn['answer'], _mainStatement);
      expect(longTurn['canFollowUp'], isTrue);
      expect(longTurn['nextQuestion'], isEmpty);
      expect(jsonEncode(longTurn['cue']), contains(_paper.bullets.first));
      page.expectQuestion(_roundingOff);
      expect(find.byType(IeltsCueCard), findsNothing);
      expect(find.byType(IeltsTurnTimer), findsNothing);
      expect(
        tester.widget<ChatComposer>(find.byType(ChatComposer)).tapToRecord,
        isFalse,
      );
      expect(page.reports, isEmpty);

      await page.answer(_shortReply);
      page.expectQuestion(_paper.part3.first);
      const discussion = 'Sharing a live event helps people feel connected.';
      await page.answer(discussion);
      final part3 = page.requests.last;
      expect(part3['part'], 3);
      expect(part3['question'], _paper.part3.first);
      expect(part3['nextQuestion'], _paper.part3.last);
      expect(part3['part2Answer'], _mainStatement);
      expect(jsonEncode(part3['dialogue']), isNot(contains(_shortReply)));
      page.expectQuestion(_paper.part3.last);
      const last = 'Yes, public concerts give everyone access to music.';
      await page.answer(last);

      final answers = (page.reports.single['answers'] as List).cast<Map>();
      expect(answers.map((a) => a['part']), [1, 1, 2, 2, 3, 3]);
      expect(answers.map((a) => a['question']), [
        ..._paper.part1,
        _paper.cue,
        _roundingOff,
        ..._paper.part3,
      ]);
      expect(answers.map((a) => a['answer']), [
        occupation,
        hours,
        _mainStatement,
        _shortReply,
        discussion,
        last,
      ]);
      expect(answers.map((a) => a['input']), everyElement('text'));
    },
  );
}

class _ExaminerPage {
  _ExaminerPage(this.tester) {
    const speech = MethodChannel('flutter_tts');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(speech, (_) async => 1);
    // Keep the whole short exchange visible, including the Part 2 cue.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(() {
      messenger.setMockMethodCallHandler(speech, null);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      api.close();
    });
  }

  final WidgetTester tester;
  final store = InMemoryLocalStore();
  final requests = <Map<String, dynamic>>[];
  final replies = <Future<http.Response>>[];
  final hints = <Map<String, dynamic>>[];
  final reports = <Map<String, dynamic>>[];
  late final api = RtcVoiceSessionApi(
    'https://example.test',
    client: MockClient(_handle),
  );

  Future<http.Response> _handle(http.Request request) async {
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    switch (request.url.path) {
      case '/speak':
        // Exercise the existing device-TTS fallback without an audio device.
        return http.Response('{}', 502);
      case '/practice/hint':
        hints.add(body);
        return http.Response('{"hint":"I am currently studying..."}', 200);
      case '/ielts/speaking/feedback':
        reports.add(body);
        return http.Response('{"feedback":"Clear examples."}', 200);
      case '/ielts/speaking/examiner':
        requests.add(body);
        if (replies.isNotEmpty) return replies.removeAt(0);
        final question = body['question'];
        final (action, next) = switch (question) {
          'Do you work or study?' when body['answer'] == 'Yes.' => (
            'follow_up',
            _clarification,
          ),
          _clarification => ('next', _personalized),
          _ when question == _paper.cue => ('follow_up', _roundingOff),
          _ => ('next', ''),
        };
        return http.Response(
          jsonEncode({'action': action, 'question': next}),
          200,
        );
      default:
        return http.Response('{}', 404);
    }
  }

  Future<void> open() async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          autoCallProvider.overrideWithValue(false),
          localStoreProvider.overrideWithValue(store),
          practiceStorageScopeProvider.overrideWithValue(
            const PracticeStorageScope('examiner-test'),
          ),
          rtcVoiceSessionApiProvider.overrideWithValue(api),
        ],
        child: const MaterialApp(home: IeltsSpeakingPracticePage(mock: _paper)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reopen() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await open();
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> answer(String text, {bool waitForExaminer = true}) async {
    if (find.byType(TextField).evaluate().isEmpty) {
      await tap(find.byKey(const ValueKey('voice-switch-text-button')));
    }
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('voice-send-button')));
    if (waitForExaminer) {
      await tester.pumpAndSettle();
    } else {
      // Avoid pumping an indeterminate progress indicator until HTTP timeout.
      await tester.pump();
    }
  }

  Iterable<String> get answers => tester
      .widgetList<ChatMessageBubble>(find.byType(ChatMessageBubble))
      .where((bubble) => bubble.message.child)
      .map((bubble) => bubble.message.text);

  Iterable<String> get questions => tester
      .widgetList<ChatMessageBubble>(find.byType(ChatMessageBubble))
      .where((bubble) => !bubble.message.child)
      .map((bubble) => bubble.message.text);

  void expectQuestion(String text) => expect(questions.last, text);
}
