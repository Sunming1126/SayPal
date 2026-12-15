import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saypal/features/realtime/voice/reply_translations.dart';
import 'package:saypal/features/realtime/voice/rtc_voice_transport.dart';
import 'package:saypal/features/realtime/voice/voice_conversation_controller.dart';

void main() {
  const reply = VoiceMessage(id: 'reply', text: 'Hello!', child: false);
  late VoiceConversationController controller;
  late VoiceChatState state;

  setUp(() {
    controller = VoiceConversationController(
      () => fail('Unexpected voice connection'),
    );
    controller.addListener((value) => state = value);
    addTearDown(controller.dispose);
  });

  test(
    'restored replies translate while offline and stay hidden after collapse',
    () async {
      await controller.startConversation(messages: [reply]);
      final response = Completer<String>();
      var requests = 0;
      final translations = ReplyTranslations(
        translate: (_) {
          requests++;
          return response.future;
        },
        onChanged: () {},
      );
      final pending = translations.toggle(reply, controller);
      expect(translations.forMessage(reply).text, '翻译中…');
      await translations.toggle(reply, controller);
      response.complete('你好！');
      await pending;
      final saved = state.messages.single;
      expect(saved.translation, '你好！');
      expect(translations.forMessage(saved).text, isEmpty);
      translations.clear();
      await translations.toggle(saved, controller);
      expect(translations.forMessage(saved).text, '你好！');
      expect(requests, 1);
      expect(state.spokenTurns, 0);
    },
  );

  test(
    'a reused ID with different text and a new session ignore late translations',
    () async {
      final response = Completer<String>();
      var updates = 0;
      final translations = ReplyTranslations(
        translate: (_) => response.future,
        onChanged: () => updates++,
      );
      final changed = reply.copy(text: 'Goodbye!');
      await controller.startConversation(messages: [changed]);
      final pending = translations.toggle(reply, controller);
      expect(translations.forMessage(changed).text, isEmpty);
      controller.storeReplyTranslation(reply.id, '你好！', sourceText: reply.text);
      expect(state.messages.single.translation, isEmpty);
      translations.clear();
      await controller.startConversation(messages: [reply]);
      response.complete('你好！');
      await pending;
      expect(updates, 1);
      expect(state.messages.single.translation, isEmpty);
      expect(translations.forMessage(reply).text, isEmpty);
    },
  );

  test(
    'simultaneous subtitle and manual requests share one translation and allow retry',
    () async {
      var requests = 0;
      final api = RtcVoiceSessionApi(
        'https://example.test',
        client: MockClient((request) async {
          requests++;
          return http.Response(
            requests == 1 ? '{"translation":" "}' : '{"translation":"ok"}',
            200,
          );
        }),
      );
      addTearDown(api.close);
      final subtitle = api.translateReply(reply.text);
      final tap = api.translateReply(' Hello! ');
      await expectLater(Future.wait([subtitle, tap]), throwsFormatException);
      expect(requests, 1);
      expect(await api.translateReply(reply.text), 'ok');
      expect(requests, 2);
    },
  );
}
