import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/features/chat/data/free_chat_topics.dart';
import 'package:saypal/features/chat/widgets/free_chat_topic_picker.dart';
import 'package:saypal/features/learning_mode/models/learning_mode.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'B2 tabs reveal later categories and the card returns its topic',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      FreeChatTopic? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  selected = await pickFreeChatTopic(
                    context,
                    mode: LearningMode.beginner,
                  );
                },
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('全部'), findsOneWidget);
      expect(find.text('推荐'), findsOneWidget);
      expect(find.text('我喜欢的水果'), findsOneWidget);
      expect(find.byType(Image), findsWidgets);
      await tester.tap(find.text('推荐'));
      await tester.pumpAndSettle();
      expect(find.text('我喜欢的水果'), findsOneWidget);
      expect(find.text('喝点什么'), findsNothing);
      for (
        var index = 0;
        index < 4 && find.text('天气与穿衣').hitTestable().evaluate().isEmpty;
        index++
      ) {
        await tester.tap(find.byTooltip('查看更多话题分类'));
        await tester.pumpAndSettle();
      }
      expect(find.text('天气与穿衣').hitTestable(), findsOneWidget);
      await tester.tap(find.text('天气与穿衣').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('今天的天气'));
      await tester.pumpAndSettle();
      expect(selected?.question, 'Is it sunny or rainy?');
    },
  );

  test(
    'all levels share categories and every distinct prompt has bundled art',
    () async {
      final questions = <String>{};
      final illustrations = <String>{};
      for (final mode in LearningMode.values) {
        final topics = freeChatTopics(mode);
        expect(topics.keys, orderedEquals(FreeChatTopicCategory.values));
        expect(topics.values.every((group) => group.length == 3), isTrue);
        final available = topics.values.expand((group) => group).toSet();
        final recommendations = recommendedFreeChatTopics(mode);
        expect(recommendations.toSet(), hasLength(6));
        expect(available, containsAll(recommendations));
        for (final topic in topics.values.expand((group) => group)) {
          expect(questions.add(topic.question), isTrue, reason: topic.title);
          expect(illustrations.add(topic.artwork), isTrue, reason: topic.title);
          final image = await rootBundle.load(
            'assets/images/topics/${topic.artwork}.webp',
          );
          expect(image.lengthInBytes, greaterThan(1000), reason: topic.title);
        }
      }
      expect(questions, hasLength(108));
      expect(illustrations, hasLength(108));
      expect(freeChatTopics(null), freeChatTopics(LearningMode.intermediate));
    },
  );

  test(
    'random topic stays in the selected level and skips the previous prompt',
    () {
      for (final mode in LearningMode.values) {
        final topics = freeChatTopics(
          mode,
        ).values.expand((group) => group).toSet();
        var last = topics.first;
        for (var draw = 0; draw < 40; draw++) {
          final next = randomFreeChatTopic(
            mode: mode,
            excludingQuestion: last.question,
          );
          expect(topics, contains(next));
          expect(next.question, isNot(last.question));
          last = next;
        }
      }
    },
  );
}
