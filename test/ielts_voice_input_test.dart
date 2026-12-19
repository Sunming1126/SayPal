import 'package:saypal/features/realtime/voice/voice_conversation_providers.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saypal/app/voice_chat_providers.dart';
import 'package:saypal/features/ielts_speaking/data/ielts_live_answer.dart';
import 'package:saypal/features/realtime/voice/conversation_context.dart';
import 'package:saypal/features/realtime/voice/websocket_voice_transport.dart';
import 'package:saypal/core/services/local_store.dart';
import 'package:saypal/core/services/practice_storage_scope.dart';
import 'package:saypal/features/chat/voice/voice_chat_controller.dart';
import 'package:saypal/features/chat/widgets/chat_message_bubble.dart';
import 'package:saypal/features/ielts_speaking/data/ielts_speaking_capture.dart';
import 'package:saypal/features/ielts_speaking/models/ielts_speaking_mock.dart';
import 'package:saypal/features/ielts_speaking/pages/ielts_speaking_practice_page.dart';
import 'package:saypal/features/ielts_speaking/widgets/ielts_speaking_controls.dart';
import 'package:saypal/features/realtime/voice/buffered_pcm_recorder.dart';
import 'package:saypal/features/realtime/voice/rtc_voice_transport.dart';

const _paper = IeltsSpeakingMock(
  id: 'voice_input',
  title: 'Live music',
  part1: ['Do you like music?', 'How often do you listen to music?'],
  cue: 'Describe a performance you enjoyed.',
  bullets: ['where it took place', 'why you liked it'],
  part3: ['Should cities fund public concerts?'],
);
const _answer = 'I like live jazz.';
final _dots = find.byKey(const ValueKey('thinking-dots-bubble'));

void main() {
  testWidgets('call ignores silence, submits speech and resumes until hangup', (tester) async {
    final page = _VoicePage(tester);
    await page.open(autoCall: true);
    expect(find.text('挂断'), findsOneWidget);
    expect(find.textContaining('Live preview'), findsOneWidget);
    final input = page.recorders.single._frames;
    input.add(Uint8List(32000));
    await tester.pump();
    expect(page.uploads, isEmpty);
    input.add(Uint8List(8000)..fillRange(0, 8000, 8));
    for (var i = 0; i < 18; i++) {
      input.add(Uint8List(3200));
    }
    await tester.pumpAndSettle();
    expect(page.answers.single.text, _answer);
    expect(page.recorders, hasLength(2));
    await page.tap(find.text('挂断'));
    expect(page.recorders.last.disposed, isTrue);
    expect(page.uploads, hasLength(1));
  });

  testWidgets(
    'release immediately shows one bubble and keeps its identity through recognition',
    (tester) async {
      final page = _VoicePage(tester);
      final recognition = page.recognition = Completer<void>();
      final decision = page.decision = Completer<void>();
      await page.open();
      expect(find.text('最长 1:00'), findsOneWidget);
      final limit = tester.getRect(find.byType(IeltsRecordingLimit));
      final mic = tester.getRect(find.byIcon(Icons.mic_rounded));
      expect(limit.bottom, lessThan(mic.top));
      expect(limit.center.dx, closeTo(mic.center.dx, 1));
      final finger = await page.hold();
      expect(find.text('剩余 1:00 · 到时自动提交'), findsOneWidget);
      expect(page.recorders.single.limit, const Duration(minutes: 1));
      final drain = page.recorders.single.drain = Completer<void>();
      await finger.up();
      await tester.pump();
      // Even a slow native recorder stop must not delay the first frame.
      expect(page.uploads, isEmpty);
      final pending = page.expectPending();
      drain.complete();
      await tester.pump();
      await tester.pump();
      expect(page.uploads, hasLength(1));
      expect(page.expectPending().id, pending.id);

      recognition.complete();
      await tester.pump();
      await tester.pump();
      expect(page.answers.single.id, pending.id);
      expect(page.answers.single.text, _answer);
      expect(page.answers.single.isProvisional, isFalse);
      expect(page.examinerAnswers, [_answer]);
      expect(_dots, findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      decision.complete();
      await tester.pumpAndSettle();
      expect(_dots, findsNothing);
      expect(page.messages.last.text, _paper.part1.last);
      await page.reopen();
      expect(page.answers.single.text, _answer);
      expect(page.messages.last.text, _paper.part1.last);
    },
  );

  testWidgets('sliding up cancels the recording without sending a turn', (
    tester,
  ) async {
    final page = _VoicePage(tester);
    await page.open();
    final finger = await page.hold();
    await finger.moveBy(const Offset(0, -80));
    await finger.up();
    await tester.pumpAndSettle();
    expect(page.recorders.single.disposed, isTrue);
    expect(page.uploads, isEmpty);
    expect(page.answers, isEmpty);
    expect(_dots, findsNothing);
    expect(find.text('最长 1:00'), findsOneWidget);
  });

  testWidgets(
    'backgrounding discards the active capture and ignores its late limit callback',
    (tester) async {
      final page = _VoicePage(tester);
      await page.open();
      final finger = await page.hold();
      final oldRecorder = page.recorders.single;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await finger.up();
      expect(oldRecorder.disposed, isTrue);
      final next = await page.hold();
      oldRecorder.onLimit();
      await tester.pump();
      expect(page.uploads, isEmpty);
      expect(find.text('松手发送'), findsOneWidget);
      await next.up();
      await tester.pumpAndSettle();
      expect(page.uploads, hasLength(1));
      expect(page.answers.single.text, _answer);
    },
  );

  testWidgets(
    'a late release after automatic submission never retries a failed upload',
    (tester) async {
      final page = _VoicePage(tester)..failNextUpload = true;
      await page.open();
      final finger = await page.hold();
      page.recorders.single.onLimit();
      await tester.pumpAndSettle();
      expect(page.uploads, hasLength(1));
      expect(page.answers, isEmpty);
      expect(_dots, findsNothing);
      expect(find.text('重试转写'), findsOneWidget);
      await finger.up();
      await tester.pumpAndSettle();
      expect(page.uploads, hasLength(1));
      expect(page.examinerAnswers, isEmpty);

      final recognition = page.recognition = Completer<void>();
      await tester.tap(find.text('重试转写'));
      await tester.pump();
      page.expectPending();
      recognition.complete();
      await tester.pumpAndSettle();
      expect(page.uploads, hasLength(2));
      expect(page.uploads.first, page.uploads.last);
      expect(page.recorders, hasLength(1));
      expect(page.examinerAnswers, [_answer]);
      expect(page.answers.single.text, _answer);
      expect(find.text('重试转写'), findsNothing);
      expect(_dots, findsNothing);
    },
  );

  testWidgets(
    'leaving during recognition discards the pending bubble and late transcript',
    (tester) async {
      final page = _VoicePage(tester);
      final recognition = page.recognition = Completer<void>();
      await page.open();
      final finger = await page.hold();
      await finger.up();
      await tester.pump();
      await tester.pump();
      page.expectPending();
      expect(page.uploads, hasLength(1));
      await page.reopen();
      recognition.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(page.recorders.single.disposed, isTrue);
      expect(page.examinerAnswers, isEmpty);
      expect(page.messages.single.text, _paper.part1.first);
      expect(find.byType(TextField), findsNothing);
      expect(_dots, findsNothing);
      await page.reopen();
      expect(page.messages.single.text, _paper.part1.first);
      expect(find.byType(TextField), findsNothing);
    },
  );

  for (final handsFree in [false, true]) {
    testWidgets(
      'Part 2 supports ${handsFree ? "tap to start and stop" : "hold and release"}',
      (tester) async {
        final page = _VoicePage(tester);
        await page.open();
        await page.tap(find.byKey(const ValueKey('ielts-part-picker')));
        await page.tap(find.text('Part 2 · 题卡陈述'));
        await page.tap(find.text('准备好了'));
        expect(find.text('最长 2:00'), findsOneWidget);
        final recognition = page.recognition = Completer<void>();
        if (handsFree) {
          await page.tap(find.byIcon(Icons.mic_rounded));
          expect(page.uploads, isEmpty);
          await tester.tap(find.byIcon(Icons.stop_rounded));
        } else {
          final finger = await page.hold();
          await finger.up();
        }
        await tester.pump();
        page.expectPending();
        expect(page.recorders.single.limit, const Duration(minutes: 2));
        recognition.complete();
        await tester.pumpAndSettle();
        expect(page.uploads, hasLength(1));
        expect(page.answers.single.text, _answer);
        expect(page.examinerAnswers, [_answer]);
        expect(_dots, findsNothing);
      },
    );
  }
}

class _Captions extends WebsocketVoiceTransport {
  _Captions() : super('https://example.test');

  @override
  Stream<Map<String, dynamic>> get events =>
      Stream.value({'type': 'partial', 'text': 'Live preview'});

  @override
  Future<void> connect({required ConversationContext context}) async {}

  @override
  Future<void> uploadBufferedAudio(Stream<Uint8List> pcm) => pcm.drain();
}

class _Recorder implements PcmRecorder {
  _Recorder(this.limit);
  final Duration limit;
  final _frames = StreamController<Uint8List>();
  late VoidCallback onLimit;
  Completer<void>? drain;
  bool disposed = false;

  @override
  Stream<Uint8List> get frames => _frames.stream;

  @override
  Future<void> start({required VoidCallback onLimit}) async {
    this.onLimit = onLimit;
    _frames.add(Uint8List(32000));
  }

  @override
  Future<void> stop() async {
    await drain?.future;
    await _frames.close();
  }

  @override
  Future<void> cancel() => _frames.close();

  @override
  Future<void> dispose() async {
    disposed = true;
    await cancel();
  }
}

class _VoicePage {
  _VoicePage(this.tester) {
    const speech = MethodChannel('flutter_tts');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(speech, (_) async => 1);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(() {
      messenger.setMockMethodCallHandler(speech, null);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      api.close();
    });
  }

  final WidgetTester tester;
  final store = InMemoryLocalStore();
  final recorders = <_Recorder>[];
  final uploads = <String>[];
  final examinerAnswers = <String>[];
  Completer<void>? recognition;
  Completer<void>? decision;
  bool failNextUpload = false;
  late final api = RtcVoiceSessionApi(
    'https://example.test',
    client: MockClient(_respond),
  );

  Future<http.Response> _respond(http.Request request) async {
    switch (request.url.path) {
      case '/ielts/speaking/transcribe':
        uploads.add(request.body);
        if (failNextUpload) {
          failNextUpload = false;
          return http.Response('{}', 503);
        }
        await recognition?.future;
        return http.Response(jsonEncode({'text': _answer}), 200);
      case '/ielts/speaking/examiner':
        examinerAnswers.add(jsonDecode(request.body)['answer'] as String);
        await decision?.future;
        return http.Response('{"action":"next","question":""}', 200);
      case '/ielts/speaking/feedback':
        return http.Response('{"feedback":"Clear answer."}', 200);
      default:
        return http.Response('{}', 404);
    }
  }

  Future<void> open({bool autoCall = false}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          if (!autoCall) autoCallProvider.overrideWithValue(false),
          localStoreProvider.overrideWithValue(store),
          practiceStorageScopeProvider.overrideWithValue(
            const PracticeStorageScope('voice-test'),
          ),
          rtcVoiceSessionApiProvider.overrideWithValue(api),
          ieltsCaptionFactoryProvider.overrideWithValue(_Captions.new),
          ieltsRecorderFactoryProvider.overrideWithValue((duration) {
            final recorder = _Recorder(duration);
            recorders.add(recorder);
            return recorder;
          }),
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

  Future<void> tap(Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<TestGesture> hold() async {
    final finger = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.mic_rounded)),
    );
    await tester.pump(kLongPressTimeout);
    await tester.pump();
    return finger;
  }

  Iterable<VoiceMessage> get messages => tester
      .widgetList<ChatMessageBubble>(find.byType(ChatMessageBubble))
      .map((bubble) => bubble.message);

  Iterable<VoiceMessage> get answers =>
      messages.where((message) => message.child);

  VoiceMessage expectPending() {
    final pending = answers.single;
    expect(pending.isProvisional, isTrue);
    expect(pending.text, '语音消息');
    expect(_dots, findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    return pending;
  }
}
