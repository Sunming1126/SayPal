import 'package:flutter/material.dart';

import '../../learning_mode/models/learning_mode.dart';

part 'free_chat_beginner_topics.dart';
part 'free_chat_intermediate_topics.dart';
part 'free_chat_advanced_topics.dart';

typedef FreeChatTopic = ({String title, String question, IconData icon});

Map<String, List<FreeChatTopic>> freeChatTopics(LearningMode? mode) =>
    switch (mode) {
      LearningMode.beginner => _beginnerTopics,
      LearningMode.intermediate => _intermediateTopics,
      LearningMode.advanced => _advancedTopics,
      null => _standardTopics,
    };
