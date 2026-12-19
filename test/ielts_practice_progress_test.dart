import 'package:saypal/features/realtime/voice/voice_conversation_providers.dart';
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
import 'package:saypal/features/ielts_speaking/data/ielts_practice_store.dart';
import 'package:saypal/features/ielts_speaking/models/ielts_practice_progress.dart';
import 'package:saypal/features/ielts_speaking/models/ielts_speaking_mock.dart';
import 'package:saypal/features/ielts_speaking/pages/ielts_speaking_practice_page.dart';
import 'package:saypal/features/ielts_speaking/widgets/ielts_speaking_controls.dart';
import 'package:saypal/features/realtime/voice/rtc_voice_transport.dart';
import 'package:saypal/features/scenario/providers/recent_practice_provider.dart';
import 'package:saypal/features/statistics/providers/statistics_providers.dart';

const _mock = IeltsSpeakingMock(
  id: 'test_music',
  title: 'Music',
  part1: ['Do you work or study?', 'How much time does that take?'],
  cue: 'Describe a song.',
  bullets: ['when you heard it', 'why you like it'],
  part3: ['How does music influence children?'],
);

void main() {
  test('reselecting the current part preserves full mode and draft', () {
    final attempt = IeltsSpeakingAttempt(_mock)
      ..submit('I study biology.')
      ..setDraft('About thirty')
      ..selectPart(IeltsSpeakingPart.introduction);
    expect(attempt.singlePart, isFalse);
    expect(attempt.draft, 'About thirty');
    expect(attempt.hintDialogue, contains('I study biology.'));
    attempt.submit('Thirty hours.');
    expect(attempt.part, IeltsSpeakingPart.longTurn);
    expect(attempt.finished, isFalse);
  });

  test(
    'full mock skips completed single parts and never double counts speech',
    () {
      final attempt = IeltsSpeakingAttempt(_mock)
        ..submit('I study.', seconds: 8)
        ..setDraft('Thirty hours')
        ..selectPart(IeltsSpeakingPart.longTurn)
        ..submit('My favourite song', typed: true, seconds: 23);
      expect(attempt.reportAnswers.single['cue'], _mock.bullets.join('\n'));
      expect(attempt.takeStatistics(), (seconds: 23, speakingTurns: 0));
      final restored = IeltsSpeakingAttempt.restore(_mock, attempt.toJson());
      expect(restored.takeStatistics(), isNull);
      restored.selectFullMock();
      expect(restored.draft, 'Thirty hours');
      restored.submit('Thirty hours weekly.', seconds: 9);
      expect(restored.part, IeltsSpeakingPart.discussion);
      restored.submit('It can build friendships.', seconds: 25);
      expect(restored.takeStatistics(), (seconds: 42, speakingTurns: 3));
      expect(restored.takeStatistics(), isNull);
      expect(restored.reportAnswers.length, 4);
    },
  );

  test(
    'local snapshots isolate learners and retain historical reports on restart',
    () async {
      final local = InMemoryLocalStore();
      final one = IeltsPracticeStore(local, 'user1');
      final two = IeltsPracticeStore(local, 'user2');
      final log = await one.load(_mock);
      log.attempt
        ..setDraft('I work')
        ..selectPart(IeltsSpeakingPart.longTurn)
        ..submit('A song I remember.');
      log.addReport('Use one more detail.');
      await one.save(log);
      final restored = await one.load(_mock);
      expect(restored.updatedAt, isNotNull);
      expect(restored.feedback, 'Use one more detail.');
      expect(restored.reports.single.count, 1);
      restored.restart();
      expect(restored.feedback, isEmpty);
      expect(restored.reports.single.feedback, 'Use one more detail.');
      restored.attempt.selectFullMock();
      expect(restored.attempt.draft, 'I work');
      expect((await two.load(_mock)).hasDraft, isFalse);
      expect((await two.load(_mock)).reports, isEmpty);
      for (var i = 0; i < 12; i++) {
        restored.addReport('Report $i');
      }
      expect(restored.reports, hasLength(IeltsPracticeProgress.maxReports));
      expect(restored.reports.first.feedback, 'Report 11');
    },
  );

  testWidgets('short answers show the time limit and final warning', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: IeltsTurnTimer(seconds: 10, onReady: null)),
      ),
    );
    expect(find.text('剩余 0:10 · 到时自动提交'), findsOneWidget);
    expect(
      tester.widget<Text>(find.textContaining('自动提交')).style?.fontWeight,
      FontWeight.bold,
    );
  });

  testWidgets(
    'Part 2 keyboard keeps the cue; resume restores drafts, reports and relevant dialogue',
    (tester) async {
      const speech = MethodChannel('flutter_tts');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(speech, (_) async => 1);
      addTearDown(() {
        messenger.setMockMethodCallHandler(speech, null);
        tester.view.resetViewInsets();
      });
      final local = InMemoryLocalStore();
      var reports = 0;
      final hints = <Map<String, dynamic>>[];
      final api = RtcVoiceSessionApi(
        'https://example.test',
        client: MockClient((req) async {
          if (req.url.path.endsWith('/speak')) return http.Response('{}', 502);
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          if (req.url.path.endsWith('/feedback')) {
            reports++;
            final answer = (body['answers'] as List).single;
            expect(answer['cue'], contains('when you heard it'));
            expect(answer['input'], 'text');
            return reports == 1
                ? http.Response('{}', 502)
                : http.Response('{"feedback":"Good details."}', 200);
          }
          if (req.url.path.endsWith('/hint')) {
            hints.add(body);
            return http.Response('{"hint":"I spend about"}', 200);
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(api.close);
      Future<void> open() async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
          autoCallProvider.overrideWithValue(false),
              localStoreProvider.overrideWithValue(local),
              practiceStorageScopeProvider.overrideWithValue(
                const PracticeStorageScope('student'),
              ),
              rtcVoiceSessionApiProvider.overrideWithValue(api),
            ],
            child: const MaterialApp(
              home: IeltsSpeakingPracticePage(mock: _mock),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Finder keyed(String name) => find.byKey(ValueKey(name));
      await open();
      await tap(keyed('ielts-part-picker'));
      await tap(find.text('Part 1 · 日常问答'));
      await tap(find.text('保持整套'));
      await tap(keyed('voice-switch-text-button'));
      await tester.enterText(find.byType(TextField), 'I study chemistry.');
      await tap(keyed('voice-switch-mic-button'));
      await tap(keyed('ielts-part-picker'));
      await tap(find.text('Part 2 · 题卡陈述'));
      await tap(find.text('准备好了'));
      await tap(keyed('voice-switch-text-button'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(find.text('• why you like it'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'I like this song.');
      await tester.pump();
      await tap(keyed('voice-send-button'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tap(find.text('生成练习报告'));
      expect(reports, 2);
      expect(find.text('Good details.'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(IeltsSpeakingPracticePage)),
      );
      final records = await container
          .read(learningRecordRepositoryProvider)
          .loadAllRecords();
      expect(records.single.speakingTurns, 0);
      expect(records.single.pronunciationScore, 0);
      expect(
        (await container.read(recentPracticeProvider.future)).single.route,
        endsWith(_mock.id),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await open();
      expect(find.text('Good details.'), findsOneWidget);
      expect(reports, 2);
      await tap(find.byTooltip('练习记录'));
      expect(find.text('Part 2 · 已答 1 题'), findsOneWidget);
      await tap(find.text('返回练习结果'));
      await tap(find.text('继续整套模拟'));
      expect(find.text('I study chemistry.'), findsOneWidget);
      await tap(keyed('voice-send-button'));
      await tap(find.byTooltip('AI 提示'));
      expect(hints.single['dialogue'], contains('I study chemistry.'));
      expect(hints.single['dialogue'], isNot(contains('I like this song.')));
    },
  );
}
