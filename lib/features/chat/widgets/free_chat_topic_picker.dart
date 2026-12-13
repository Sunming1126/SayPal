import 'dart:math';

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/app_theme.dart';
import '../../learning_mode/models/learning_mode.dart';
import '../data/free_chat_topics.dart';
import 'free_chat_topic_card.dart';
import 'free_chat_topic_category_bar.dart';

FreeChatTopic randomFreeChatTopic({
  LearningMode? mode,
  String? excludingQuestion,
}) {
  final items = freeChatTopics(mode).values
      .expand((group) => group)
      .where((topic) => topic.question != excludingQuestion)
      .toList();
  return items[Random().nextInt(items.length)];
}

Future<FreeChatTopic?> pickFreeChatTopic(
  BuildContext context, {
  LearningMode? mode,
}) => showModalBottomSheet<FreeChatTopic>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: false,
  backgroundColor: Colors.transparent,
  barrierColor: const Color(0x66141E32),
  elevation: 0,
  builder: (_) => _TopicPicker(mode: mode ?? LearningMode.intermediate),
);

class _TopicPicker extends StatefulWidget {
  const _TopicPicker({required this.mode});

  final LearningMode mode;
  @override
  State<_TopicPicker> createState() => _TopicPickerState();
}

class _TopicPickerState extends State<_TopicPicker> {
  static const _corners = BorderRadius.vertical(top: Radius.circular(28));
  static const _all = '全部';
  static const _recommended = '推荐';
  String _category = _all;

  late final _catalog = freeChatTopics(widget.mode);
  late final _tabs = <String, List<FreeChatTopic>>{
    _all: _catalog.values.expand((group) => group).toList(growable: false),
    _recommended: recommendedFreeChatTopics(widget.mode),
    for (final category in FreeChatTopicCategory.values)
      category.label: _catalog[category]!,
  };

  @override
  Widget build(BuildContext context) {
    final topics = _tabs[_category]!;
    return FractionallySizedBox(
      heightFactor: .70,
      child: ClipRRect(
        borderRadius: _corners,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              bottom: -28,
              child: IgnorePointer(
                child: AdaptiveGlass(
                  shape: LiquidRoundedSuperellipse(borderRadius: 28),
                  settings: LiquidGlassSettings(
                    glassColor: Color(0xEEF7FAFF),
                    thickness: 12,
                    blur: 9,
                    chromaticAberration: .004,
                    lightIntensity: .36,
                    saturation: 1,
                    ambientRim: .18,
                  ),
                  allowElevation: false,
                  child: SizedBox.expand(),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: _corners,
                border: Border.all(color: Colors.white.withValues(alpha: .78)),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00F7FAFF), Color(0xDDF8FAFF)],
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    const SizedBox(height: 13),
                    Container(
                      width: 34,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.textSecondary.withValues(alpha: .55),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '选择话题',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FreeChatTopicCategoryBar(
                      categories: _tabs.keys.toList(growable: false),
                      selected: _category,
                      onSelected: (category) =>
                          setState(() => _category = category),
                    ),
                    Expanded(
                      child: GridView.builder(
                        key: ValueKey(_category),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 1.33,
                            ),
                        itemCount: topics.length,
                        itemBuilder: (context, index) => FreeChatTopicCard(
                          topic: topics[index],
                          mode: widget.mode,
                          index: index,
                          onTap: () => Navigator.pop(context, topics[index]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
