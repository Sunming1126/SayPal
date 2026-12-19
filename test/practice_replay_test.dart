import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saypal/app/voice_chat_providers.dart';
import 'package:saypal/core/services/practice_storage_scope.dart';
import 'package:saypal/features/learning_mode/models/learning_mode.dart';
import 'package:saypal/features/realtime/voice/conversation_context.dart';
import 'package:saypal/features/realtime/voice/pages/practice_conversation_page.dart';
import 'package:saypal/features/realtime/voice/rtc_voice_transport.dart';
import 'package:saypal/features/realtime/voice/voice_conversation_providers.dart';
import 'package:saypal/features/realtime/voice/voice_transport.dart';

void main() {
  const welcome = 'Which book would you recommend?';
  const seminarOpening =
      'Where would you draw the line between AI assistance and academic misconduct?';
  const seminarTranslation = '你认为 AI 辅助与学术不端之间的界限在哪里？';
  const translateGreeting = ValueKey('practice-translation-welcome-Books');
  const greeting = ValueKey('practice-replay-welcome-Books');
  const mute = ValueKey('roleplay-mute-button');

  Future<void> mountPractice(
    WidgetTester tester,
    _Room room,
    MockClient client, {
    bool tutoring = false,
    String opening = welcome,
  }) async {
    final api = RtcVoiceSessionApi(
      'https://example.test',
      client: client,
      token: 'widget-test',
    );
    addTearDown(api.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          nativeVoiceRecordingProvider.overrideWithValue(true),
          practiceStorageScopeProvider.overrideWithValue(
            const PracticeStorageScope(null),
          ),
          voiceTransportFactoryProvider.overrideWithValue(() => room),
          rtcVoiceSessionApiProvider.overrideWithValue(api),
        ],
        child: MaterialApp(
          home: PracticeConversationPage(
            context: ConversationContext(
              kind: tutoring
                  ? ConversationKind.customRoleplay
                  : ConversationKind.roleplay,
              learningMode: LearningMode.advanced,
              title: 'Books',
              isTutoring: tutoring,
            ),
            welcome: opening,
            objectives: const ['Discuss a book'],
            finishedLabel: 'Done',
            showFavorite: !tutoring,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('挂断'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('call-manual')));
    await tester.pumpAndSettle();
  }

  http.Response translatedOpening() => http.Response.bytes(
    utf8.encode(jsonEncode({'translation': seminarTranslation})),
    200,
    headers: const {'content-type': 'application/json'},
  );

  void checkTranslationRequest(http.Request request) {
    expect(request.method, 'POST');
    expect(request.url.path, '/translate');
    expect(request.headers['authorization'], 'Bearer widget-test');
    final payload = jsonDecode(utf8.decode(request.bodyBytes));
    expect(payload['text'], seminarOpening);
    expect(payload['target'], 'zh');
  }

  testWidgets(
    'local opening translates without a learner turn and reuses its translation',
    (tester) async {
      final room = _Room();
      final requests = <http.Request>[];
      final response = Completer<http.Response>();
      await mountPractice(
        tester,
        room,
        MockClient((request) async {
          requests.add(request);
          return response.future;
        }),
        opening: seminarOpening,
      );
      final toggle = find.byKey(translateGreeting);
      expect(find.text(seminarTranslation), findsNothing);
      await tester.tap(toggle);
      await tester.pump();
      expect(find.text('翻译中…'), findsOneWidget);
      checkTranslationRequest(requests.single);
      expect(room.sent, isEmpty);
      response.complete(translatedOpening());
      await tester.pumpAndSettle();
      expect(find.text(seminarTranslation), findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text(seminarTranslation), findsNothing);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text(seminarTranslation), findsOneWidget);
      expect(requests, hasLength(1));
      expect(room.sent, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'a failed opening translation retries on the very next button tap',
    (tester) async {
      final room = _Room();
      final requests = <http.Request>[];
      await mountPractice(
        tester,
        room,
        MockClient((request) async {
          requests.add(request);
          if (requests.length == 1) return http.Response('{}', 502);
          return translatedOpening();
        }),
        opening: seminarOpening,
      );
      final toggle = find.byKey(translateGreeting);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      checkTranslationRequest(requests.single);
      expect(find.text(seminarTranslation), findsNothing);
      expect(find.byTooltip('重试翻译'), findsOneWidget);
      expect(room.sent, isEmpty);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(requests, hasLength(2));
      checkTranslationRequest(requests.last);
      expect(find.text(seminarTranslation), findsOneWidget);
      expect(room.sent, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'roleplay hints translate and fill a draft before a single explicit send',
    (tester) async {
      final room = _Room();
      const answer = 'I would recommend a short mystery novel.';
      const translation = '我会推荐一本短篇推理小说。';
      final requests = <String>[];
      await mountPractice(
        tester,
        room,
        MockClient((request) async {
          requests.add(request.url.path);
          final data = jsonDecode(utf8.decode(request.bodyBytes));
          if (request.url.path.endsWith('/translate')) {
            expect(data['text'], answer);
            expect(data['target'], 'zh');
            expect(data['hintContext'], '先说明你喜欢的类型。');
            return http.Response.bytes(
              utf8.encode(jsonEncode({'translation': translation})),
              200,
              headers: const {'content-type': 'application/json'},
            );
          }
          expect(request.url.path, endsWith('/practice/hint'));
          expect(data['mode'], 'chat');
          expect(data['learningMode'], 'advanced');
          expect(data['question'], welcome);
          return http.Response.bytes(
            utf8.encode(jsonEncode({'hint': '先说明你喜欢的类型。\n$answer'})),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }),
      );
      await tester.tap(find.byKey(const ValueKey('chat-hint-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('翻译参考表达'));
      await tester.pumpAndSettle();
      expect(find.text(translation), findsOneWidget);
      await tester.tap(find.text('填入回答'));
      await tester.pumpAndSettle();
      expect(requests, hasLength(2));
      expect(room.sent, isEmpty);
      final draft = tester
          .widget<TextField>(find.byType(TextField))
          .controller!;
      expect(draft.text, answer);
      await tester.tap(find.byKey(const ValueKey('voice-send-button')));
      await tester.pump();
      expect(room.sent, [answer]);
      expect(draft.text, isEmpty);
      room.emit({'type': 'done'});
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'roleplay replays its opening and RTC text, caching repeated audio',
    (tester) async {
      final room = _Room();
      final requested = <String>[];
      await mountPractice(
        tester,
        room,
        MockClient((request) async {
          requested.add(jsonDecode(request.body)['text'] as String);
          return http.Response('{"audio":"YWJj"}', 200);
        }),
      );
      await tester.tap(find.byKey(greeting));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(greeting));
      await tester.pumpAndSettle();
      expect(requested, [welcome]);
      expect(room.playbacks, hasLength(2));
      room.emit({
        'type': 'reply_segment',
        'id': 'q2',
        'text': 'Why that book?',
      });
      room.emit({'type': 'done'});
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('practice-replay-q2')));
      await tester.pumpAndSettle();
      expect(requested.last, 'Why that book?');
      expect(room.playbacks.last, [97, 98, 99]);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'tutoring cancels stale playback on mute and falls back to device speech',
    (tester) async {
      final room = _Room();
      final pending = Completer<http.Response>();
      var requests = 0;
      const tts = MethodChannel('flutter_tts');
      final messenger = tester.binding.defaultBinaryMessenger;
      final spoken = <String>[];
      messenger.setMockMethodCallHandler(tts, (call) async {
        if (call.method == 'speak') spoken.add(call.arguments as String);
        return 1;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(tts, null));
      await mountPractice(
        tester,
        room,
        MockClient((request) async {
          if (++requests == 1) return pending.future;
          return http.Response('{}', 502);
        }),
        tutoring: true,
      );
      await tester.tap(find.byKey(greeting));
      await tester.pump();
      expect(requests, 1);
      await tester.tap(find.byKey(mute));
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(find.byKey(greeting)).onPressed, isNull);
      pending.complete(http.Response('{"audio":"YWJj"}', 200));
      await tester.pumpAndSettle();
      expect(room.playbacks, isEmpty);
      expect(spoken, isEmpty);
      await tester.tap(find.byKey(mute));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(greeting));
      await tester.pumpAndSettle();
      expect(spoken, [welcome]);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}

class _Room implements VoiceTransport {
  final _events = StreamController<Map<String, dynamic>>.broadcast(sync: true);
  final playbacks = <Uint8List>[];
  final sent = <String>[];
  @override
  Stream<Map<String, dynamic>> get events => _events.stream;
  void emit(Map<String, dynamic> event) => _events.add(event);
  @override
  Future<void> connect({required ConversationContext context}) async {
    emit({'type': 'ready'});
  }

  @override
  Future<void> record({required bool automaticEnd, required void Function() onEnd}) async {}
  @override
  Future<void> cancelRecording() async {}
  @override
  Future<void> play(Uint8List bytes) async => playbacks.add(bytes);
  @override
  Future<void> send(Map<String, dynamic> command) async {
    if (command['type'] == 'text') sent.add(command['text'] as String);
  }

  @override
  Future<void> setSessionActive(bool active) async {}
  @override
  Future<void> setPlaybackMuted(bool muted) async {}
  @override
  Future<void> close() => _events.close();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
