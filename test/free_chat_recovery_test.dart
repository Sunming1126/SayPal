import 'package:saypal/features/realtime/voice/voice_conversation_providers.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saypal/app/voice_chat_providers.dart';
import 'package:saypal/core/services/local_store.dart';
import 'package:saypal/core/services/practice_storage_scope.dart';
import 'package:saypal/features/chat/models/chat_session.dart';
import 'package:saypal/features/chat/pages/voice_chat_page.dart';
import 'package:saypal/features/chat/providers/chat_session_providers.dart';
import 'package:saypal/features/learning_mode/models/learning_mode.dart';
import 'package:saypal/features/learning_mode/providers/learning_mode_providers.dart';
import 'package:saypal/features/realtime/voice/conversation_context.dart';
import 'package:saypal/features/realtime/voice/rtc_voice_transport.dart';
import 'package:saypal/features/realtime/voice/voice_conversation_controller.dart';
import 'package:saypal/features/realtime/voice/voice_transport.dart';

void main() {
  testWidgets('retry restores the draft and hints wait for the last subtitle', (
    tester,
  ) async {
    final room = _ChatRoom()..failSend = true;
    final api = RtcVoiceSessionApi(
      'https://example.test',
      client: MockClient((request) async {
        expect(request.url.path, '/speak');
        return http.Response('{"audio":"YWJj"}', 200);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          nativeVoiceRecordingProvider.overrideWithValue(true),
          voiceTransportFactoryProvider.overrideWithValue(() => room),
          learningModeProvider.overrideWith(
            (_) async => LearningMode.intermediate,
          ),
          practiceStorageScopeProvider.overrideWithValue(
            const PracticeStorageScope('qa'),
          ),
          rtcVoiceSessionApiProvider.overrideWithValue(api),
        ],
        child: const MaterialApp(home: VoiceChatPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('挂断'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('call-keyboard')));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.enterText(field, 'My draft');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('voice-send-button')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'My draft');
    room.failSend = false;
    await tester.tap(find.text('再试一次'));
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    room.emit({'type': 'reply_segment', 'id': 'one', 'text': 'Sounds fun.'});
    await tester.pumpAndSettle();
    final hintButton = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'AI 提示',
    );
    expect(tester.widget<IconButton>(hintButton).onPressed, isNull);
    room.emit({'type': 'done'});
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(hintButton).onPressed, isNotNull);
    await tester.tap(find.byKey(const ValueKey('replay-one')));
    await tester.pumpAndSettle();
    expect(room.played.single, [97, 98, 99]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  test(
    'failed text stays out of history and is counted only after retry',
    () async {
      final room = _ChatRoom()..failSend = true;
      final records = <int>[];
      final controller = VoiceConversationController(
        () => room,
        savePractice: (_, _, turns) async => records.add(turns),
      );
      late VoiceChatState state;
      controller.addListener((next) => state = next);
      addTearDown(controller.dispose);
      await controller.sendText('I enjoy painting.');
      expect(state.unsentText, 'I enjoy painting.');
      expect(state.messages, isEmpty);
      expect(state.displayMessages, isEmpty);
      expect(state.spokenTurns, 0);
      expect(state.canStartTurn, isTrue);

      room.failSend = false;
      await controller.sendText(state.unsentText);
      expect(state.displayMessages.single.text, 'I enjoy painting.');
      expect(state.messages, isEmpty);
      room.emit({'type': 'reply_segment', 'id': 'one', 'text': 'Nice!'});
      expect(state.canStartTurn, isFalse);
      expect(state.unsentText, isEmpty);
      room.emit({
        'type': 'reply_segment',
        'id': 'two',
        'text': 'What do you paint?',
      });
      room.emit({'type': 'done'});
      expect(state.canStartTurn, isTrue);
      expect(
        state.messages.where((message) => message.child).single.id,
        'echo',
      );
      expect(state.spokenTurns, 1);
      await controller.pause();
      expect(records, [1]);
    },
  );

  test(
    'no answer and preflight errors leave a draft, never a fake turn',
    () async {
      final rooms = <_ChatRoom>[];
      final controller = VoiceConversationController(() {
        final room = _ChatRoom()..failConnect = rooms.isEmpty;
        rooms.add(room);
        return room;
      });
      late VoiceChatState state;
      controller.addListener((next) => state = next);
      addTearDown(controller.dispose);
      await controller.sendText('Keep this');
      expect(state.unsentText, 'Keep this');
      expect(state.messages, isEmpty);
      await controller.sendText(state.unsentText);
      rooms.last.emit({'type': 'done'});
      expect(state.unsentText, 'Keep this');
      expect(state.error, isNotEmpty);
      expect(state.spokenTurns, 0);
      expect(state.messages, isEmpty);
      await controller.startConversation();
      expect(state.unsentText, isEmpty);
    },
  );

  test(
    'only the selected chat sends six bounded lines and retains older texts',
    () async {
      final rooms = <_ChatRoom>[];
      final controller = VoiceConversationController(() {
        final room = _ChatRoom();
        rooms.add(room);
        return room;
      }, loadLearningMode: () async => LearningMode.advanced);
      late VoiceChatState state;
      controller.addListener((next) => state = next);
      addTearDown(controller.dispose);
      await controller.startConversation(
        messages: [
          for (var i = 0; i < 50; i++)
            VoiceMessage(
              id: 'old-$i',
              text: i == 49 ? 'long\n${'英' * 500}' : 'text-$i',
              child: i.isEven,
              translation: 'private translation',
            ),
        ],
      );
      await controller.sendText('Continue');
      final history = rooms.single.context.recentDialogue;
      expect(history, hasLength(6));
      expect(history.first, (learner: true, text: 'text-44'));
      expect(history.last.text.runes, hasLength(240));
      expect(history.last.text, isNot(contains('\n')));
      final packet = jsonEncode(rooms.single.context.toJson());
      expect(packet, isNot(contains('private translation')));
      expect(packet, isNot(contains('Continue')));
      expect(packet, isNot(contains('old-')));
      rooms.single.emit({'type': 'reply', 'id': 'reply', 'reply': 'OK.'});
      rooms.single.emit({'type': 'done'});
      expect(state.messages, hasLength(52));
      expect(state.messages.first.text, 'text-0');
      await controller.startConversation();
      await controller.sendText('New chat');
      expect(rooms.last.context.recentDialogue, isEmpty);
      expect(rooms.last.context.toJson(), isNot(contains('recentDialogue')));
      expect(state.messages, isEmpty);
    },
  );

  test('explicit course level is not replaced by the account mode', () async {
    final room = _ChatRoom();
    final controller = VoiceConversationController(
      () => room,
      context: const ConversationContext(
        kind: ConversationKind.customRoleplay,
        learningMode: LearningMode.advanced,
      ),
      loadLearningMode: () async => LearningMode.beginner,
    );
    addTearDown(controller.dispose);
    await controller.connect();
    expect(room.context.learningMode, LearningMode.advanced);
  });

  test('guest, signed-in and different user histories stay separate', () async {
    final store = InMemoryLocalStore();
    final active = StateProvider<String?>((_) => null);
    final container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        practiceStorageScopeProvider.overrideWith(
          (ref) => PracticeStorageScope(ref.watch(active)),
        ),
      ],
    );
    addTearDown(container.dispose);
    final now = DateTime.now();
    ChatSession record(String id) => ChatSession(
      id: id,
      title: id,
      createdAt: now,
      updatedAt: now,
      messages: const [],
    );
    final guest = container.read(chatSessionRepositoryProvider);
    await guest.save(record('guest'));
    container.read(active.notifier).state = 'user 1';
    final first = container.read(chatSessionRepositoryProvider);
    expect(await first.load(), isEmpty);
    await Future.wait([first.save(record('a')), first.save(record('b'))]);
    container.read(active.notifier).state = 'user 2';
    expect(await container.read(chatSessionRepositoryProvider).load(), isEmpty);
    container.read(active.notifier).state = 'user 1';
    expect(
      (await container.read(chatSessionRepositoryProvider).load()).map(
        (s) => s.id,
      ),
      unorderedEquals(['a', 'b']),
    );
    expect((await guest.load()).single.id, 'guest');
  });

  test(
    'a resumed RTC conversation bypasses the empty prefetch and can synthesize audio',
    () async {
      final contexts = <Map>[];
      final api = RtcVoiceSessionApi(
        'https://example.test',
        client: MockClient((request) async {
          if (request.url.path.endsWith('/speak')) {
            expect(jsonDecode(request.body)['text'], 'Try again.');
            return http.Response('{"audio":"YWJj"}', 200);
          }
          contexts.add(jsonDecode(request.body)['context'] as Map);
          return http.Response(
            jsonEncode({
              'sessionId': 'session-${contexts.length}',
              'appId': 'app',
              'roomId': 'room',
              'userId': 'learner',
              'botUserId': 'teacher',
              'token': 'room-token',
              'expiresAt': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 900,
            }),
            200,
          );
        }),
      );
      addTearDown(api.close);
      const chat = ConversationContext.freeChat();
      api.prefetchFreeChat(LearningMode.beginner);
      await api.take(
        chat.withLearningMode(
          LearningMode.beginner,
          recentDialogue: [(learner: true, text: 'My cat is orange.')],
        ),
      );
      expect(contexts, hasLength(2));
      expect(contexts.first, isNot(contains('recentDialogue')));
      expect(contexts.last['recentDialogue'], [
        {'role': 'learner', 'text': 'My cat is orange.'},
      ]);
      expect(await api.synthesizeReplay('Try again.'), [97, 98, 99]);
    },
  );
}

class _ChatRoom implements VoiceTransport {
  final _events = StreamController<Map<String, dynamic>>.broadcast(sync: true);
  late ConversationContext context;
  bool failSend = false;
  bool failConnect = false;
  final played = <Uint8List>[];

  @override
  Future<void> record({required bool automaticEnd, required void Function() onEnd}) async {}
  @override
  Future<void> cancelRecording() async {}
  @override
  Future<void> play(Uint8List bytes) async => played.add(bytes);

  @override
  Stream<Map<String, dynamic>> get events => _events.stream;
  void emit(Map<String, dynamic> event) => _events.add(event);

  @override
  Future<void> connect({required ConversationContext context}) async {
    if (failConnect) throw const VoiceFailure('offline', retryable: false);
    this.context = context;
    emit({'type': 'ready'});
  }

  @override
  Future<void> send(Map<String, dynamic> command) async {
    if (command['type'] == 'configure') return;
    emit({'type': 'transcript', 'id': 'echo', 'text': command['text']});
    if (failSend) throw const VoiceFailure('failed');
  }

  @override
  Future<void> setSessionActive(bool active) async {}
  @override
  Future<void> cancelPendingTurn() async {}
  @override
  Future<void> close() => _events.close();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
