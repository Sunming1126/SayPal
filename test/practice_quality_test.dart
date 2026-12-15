import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/core/services/practice_storage_scope.dart';
import 'package:saypal/features/chat/models/practice_hint.dart';
import 'package:saypal/features/chat/widgets/chat_composer.dart';
import 'package:saypal/features/chat/widgets/practice_hint_sheet.dart';
import 'package:saypal/features/ielts_speaking/data/ielts_speaking_bank.dart';
import 'package:saypal/features/ielts_speaking/widgets/ielts_feedback_text.dart';
import 'package:saypal/features/realtime/voice/voice_conversation_controller.dart';
import 'package:saypal/features/scenario/data/roleplay_hint_context.dart';
import 'package:saypal/features/learning_mode/models/learning_mode.dart';
import 'package:saypal/features/scenario/data/tutoring_catalog.dart';
import 'package:saypal/features/scenario/pages/guided_tutoring_page.dart';
import 'package:saypal/features/scenario/providers/recent_practice_provider.dart';
import 'package:saypal/features/vocabulary/providers/vocabulary_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('feedback renders headings and emphasis without raw markers', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: IeltsFeedbackText('### 回答结构\n1. **连贯性**：补充一个例子。')),
      ),
    );
    final content = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(content.textSpan!.toPlainText(), '回答结构\n1. 连贯性：补充一个例子。');
  });

  test('guided lesson hints use the opening and selected lesson level', () {
    final lesson = tutoringThemes.first.lessons.firstWhere(
      (lesson) => lesson.learningMode == LearningMode.advanced,
    );
    final context = guidedTutoringContext(lesson);
    final hint = roleplayHintContext(context, [
      VoiceMessage(id: 'open', text: lesson.guide!.opening, child: false),
    ], completed: 0);
    expect(hint['question'], lesson.guide!.opening);
    expect(hint['dialogue'], contains(lesson.guide!.goals.first));
    expect(hint['learningMode'], 'advanced');
  });

  test('each mock has a Chinese title and searchable prompts', () async {
    final bank = decodeIeltsSpeakingBank(
      await rootBundle.loadString(ieltsSpeakingBankAsset),
    );
    expect(ieltsTopicTitles.keys.toSet(), bank.map((item) => item.id).toSet());
    expect(
      bank.where((mock) => matchesIeltsTopic(mock, '音乐')).single.id,
      'set_music_and_memory_802',
    );
    expect(
      matchesIeltsTopic(bank.first, bank.first.part3.first.toUpperCase()),
      isTrue,
    );
    for (final entry in ieltsFeaturedCovers.entries) {
      expect(ieltsTopicTitles, contains(entry.key));
      expect(File(entry.value).existsSync(), isTrue);
    }
  });

  test(
    'speaking workshops have complete level-specific lessons and bounded contexts',
    () {
      final ids = <String>{};
      for (final theme in tutoringThemes) {
        expect(
          theme.lessons.map((lesson) => lesson.learningMode).toSet(),
          LearningMode.values.toSet(),
        );
        for (final lesson in theme.lessons) {
          expect(ids.add(lesson.id), isTrue);
          if (lesson.guide == null) continue;
          final session = guidedTutoringContext(lesson);
          expect(session.isTutoring, isTrue);
          expect(
            session.situation.length,
            lessThanOrEqualTo(240),
            reason: lesson.id,
          );
          expect(session.objectives.toSet(), hasLength(3));
          expect(session.toJson()['learningMode'], lesson.learningMode.name);
          expect(
            File(lesson.artwork).existsSync(),
            isTrue,
            reason: lesson.artwork,
          );
        }
      }
      expect(ids, hasLength(140));
    },
  );

  test('legacy free-form hints do not insert Chinese into answers', () {
    expect(
      PracticeHint.parse('先讲一个细节。 I went with a friend.').english,
      'I went with a friend.',
    );
    expect(PracticeHint.parse('可以用 good 来说说感受。').english, isEmpty);
    expect(
      PracticeHint.parse('先说明理由。\n“I love music.”').english,
      'I love music.',
    );
  });

  test('guest, signed-in and signed-out records stay isolated', () async {
    final scope = StateProvider<PracticeStorageScope>(
      (_) => const PracticeStorageScope(null),
    );
    final container = ProviderContainer(
      overrides: [
        practiceStorageScopeProvider.overrideWith((ref) => ref.watch(scope)),
      ],
    );
    addTearDown(container.dispose);
    Future<void> add(String label) async {
      await container.read(recentPracticeProvider.notifier).record((
        title: label,
        route: '/scenario/ielts-speaking/$label',
        tutoring: false,
      ));
    }

    Future<List<String>> read() async => (await container.read(
      recentPracticeProvider.future,
    )).map((r) => r.title).toList();
    await add('guest');
    container.read(scope.notifier).state = const PracticeStorageScope('user-A');
    expect(await read(), isEmpty);
    await add('account-A');
    container.read(scope.notifier).state = const PracticeStorageScope('user-B');
    expect(await read(), isEmpty);
    container.read(scope.notifier).state = const PracticeStorageScope('user-A');
    expect(await read(), ['account-A']);
    container.read(scope.notifier).state = const PracticeStorageScope(null);
    expect(await read(), ['guest']);
  });

  testWidgets(
    'refresh, save and append a hint without sending or losing the draft',
    (tester) async {
      final input = TextEditingController(text: 'I like music.');
      final key = GlobalKey<ChatComposerState>();
      final container = ProviderContainer(
        overrides: [
          practiceStorageScopeProvider.overrideWithValue(
            const PracticeStorageScope(null),
          ),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(input.dispose);
      int requests = 0;
      int sent = 0;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ChatComposer(
                  key: key,
                  ready: true,
                  recording: false,
                  input: input,
                  maxTextLength: 1500,
                  onMicCancel: () {},
                  onMicStart: () {},
                  onMicRelease: () {},
                  onSendText: (_) => sent++,
                  onHint: () => showPracticeHint(
                    context,
                    input: input,
                    composerKey: key,
                    load: () async => ++requests == 1
                        ? '试着举例。\nFor example, …'
                        : '接着说原因。\nIt helps me relax.',
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder target) async {
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(find.byKey(const ValueKey('chat-hint-button')));
      await tap(find.text('换一个'));
      expect(find.text('It helps me relax.'), findsOneWidget);
      await tap(find.text('收藏表达'));
      expect(
        (await container.read(vocabularyRepositoryProvider).loadWords())
            .single
            .word,
        'It helps me relax.',
      );
      await tap(find.text('填入回答'));
      expect(input.text, 'I like music. It helps me relax.');
      expect(find.byType(TextField), findsOneWidget);
      expect(sent, 0);
    },
  );
}
