import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/features/chat/data/free_chat_topics.dart';
import 'package:saypal/features/chat/widgets/free_chat_topic_picker.dart';
import 'package:saypal/features/learning_mode/models/learning_mode.dart';

void main() {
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
      expect(find.text('我喜欢的水果'), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(4));
      await tester.tap(find.byTooltip('查看更多话题分类'));
      await tester.pumpAndSettle();
      expect(find.text('天气与穿衣').hitTestable(), findsOneWidget);
      await tester.tap(find.text('天气与穿衣').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('今天的天气'));
      await tester.pumpAndSettle();
      expect(selected?.question, 'Is it sunny or rainy?');
    },
  );

  test(
    'each level has its own representative categories and unique prompts',
    () {
      final categories = {
        LearningMode.beginner: ['动物', '学校', '出门与礼貌'],
        LearningMode.intermediate: ['校园与学习', '健康与习惯', '合作与选择'],
        LearningMode.advanced: ['大学与科研', '实习与职业', '数据与证据'],
      };
      final questions = <String>{};
      for (final mode in LearningMode.values) {
        final topics = freeChatTopics(mode);
        expect(topics, hasLength(9));
        expect(topics.keys, containsAll(categories[mode]!));
        expect(topics.values.every((group) => group.length == 4), isTrue);
        for (final topic in topics.values.expand((group) => group)) {
          expect(questions.add(topic.question), isTrue, reason: topic.title);
        }
      }
      expect(questions, hasLength(108));
      expect(
        freeChatTopics(null).values.expand((group) => group),
        hasLength(20),
      );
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
