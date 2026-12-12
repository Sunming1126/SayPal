import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

import '../../learning_mode/models/learning_mode.dart';
import '../data/free_chat_topics.dart';

FreeChatTopic randomFreeChatTopic({LearningMode? mode, String? excludingQuestion}) {
  final items = freeChatTopics(mode).values
      .expand((group) => group)
      .where((topic) => topic.question != excludingQuestion)
      .toList();
  return items[Random().nextInt(items.length)];
}

Future<FreeChatTopic?> pickFreeChatTopic(BuildContext context, {LearningMode? mode}) =>
    showModalBottomSheet<FreeChatTopic>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _TopicPicker(topics: freeChatTopics(mode)),
    );

class _TopicPicker extends StatefulWidget {
  const _TopicPicker({required this.topics});

  final Map<String, List<FreeChatTopic>> topics;
  @override
  State<_TopicPicker> createState() => _TopicPickerState();
}

class _TopicPickerState extends State<_TopicPicker> {
  late String _category = widget.topics.keys.first;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: FractionallySizedBox(
      heightFactor: .72,
      child: Column(
        children: [
          Text('选择话题', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final category in widget.topics.keys)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(category),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: GridView.count(
              key: ValueKey(_category),
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              childAspectRatio: 1.25,
              children: [
                for (final topic in widget.topics[_category]!)
                  Card(
                    color: AppColors.primarySoft,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.pop(context, topic),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              topic.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Icon(
                                topic.icon,
                                size: 32,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
