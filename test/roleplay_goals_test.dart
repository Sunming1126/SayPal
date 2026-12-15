import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/features/realtime/voice/conversation_context.dart';
import 'package:saypal/features/realtime/voice/voice_conversation_controller.dart';
import 'package:saypal/features/realtime/voice/voice_transport.dart';
import 'package:saypal/features/scenario/data/practice_catalog_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every catalog scene advances only on relevant expressions', () async {
    final catalog = await PracticeCatalogRepository().catalog();
    final examples =
        jsonDecode(
              await File(
                'test/fixtures/roleplay_goal_examples.json',
              ).readAsString(),
            )
            as Map<String, dynamic>;
    for (final scene in catalog.scenarios) {
      for (final item in [scene, ...scene.variants.values]) {
        final level = item.variantLevel;
        final key = level == null ? item.id : '${item.id}/${level.name}';
        final goals = item.goalCriteria!;
        final lines = (examples[key] as List).cast<String>();
        expect(lines, hasLength(item.objectives.length), reason: key);
        var greetings = 0;
        for (var i = 0; i < 3; i++) {
          greetings = goals.advance(greetings, 'Hello!');
        }
        expect(greetings, lessThanOrEqualTo(1), reason: key);
        var completed = 0;
        for (final line in lines) {
          expect(
            goals.advance(completed, 'I bought an umbrella yesterday.'),
            completed,
            reason: key,
          );
          expect(goals.advance(completed, line), completed + 1, reason: key);
          completed++;
          expect(goals.advance(completed, line), completed, reason: key);
        }
      }
    }
  });

  test('legacy turn events cannot award official or custom goals', () async {
    final catalog = await PracticeCatalogRepository().catalog();
    final scene = catalog.scenarios.firstWhere(
      (s) => s.id == 'family-breakfast',
    );
    for (final custom in [false, true]) {
      final transport = _TranscriptTransport();
      final controller = VoiceConversationController(
        () => transport,
        context: ConversationContext(
          kind: custom
              ? ConversationKind.customRoleplay
              : ConversationKind.roleplay,
          objectives: scene.objectives,
          goalCriteria: custom ? null : scene.goalCriteria,
        ),
      );
      addTearDown(controller.dispose);
      late VoiceChatState state;
      controller.addListener((value) => state = value);
      await controller.connect();
      expect(state.botReady, isTrue);
      transport.emit({'type': 'practice_progress', 'completed': 3});
      expect(state.completedObjectives, 0);
      transport.emit({'type': 'transcript', 'id': 'a', 'text': 'Hello!'});
      expect(state.completedObjectives, 0);
      transport.emit({
        'type': 'transcript',
        'id': 'b',
        'text': 'Milk and an egg, thank   you!',
      });
      expect(state.completedObjectives, custom ? 0 : 3);
    }
  });
}

class _TranscriptTransport implements VoiceTransport {
  final _events = StreamController<Map<String, dynamic>>.broadcast(sync: true);

  @override
  Stream<Map<String, dynamic>> get events => _events.stream;

  void emit(Map<String, dynamic> event) => _events.add(event);

  @override
  Future<void> connect({required ConversationContext context}) async {
    emit({'type': 'ready'});
  }

  @override
  Future<void> send(Map<String, dynamic> command) async {}

  @override
  Future<void> setSessionActive(bool active) async {}

  @override
  Future<void> close() => _events.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
