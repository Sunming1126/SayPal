import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ielts_speaking_mock.dart';
import 'ielts_topic_titles.dart';

export 'ielts_topic_titles.dart';

const ieltsSpeakingBankAsset = 'assets/content/ielts_speaking_mock_sets.json';
const ieltsSpeakingSourceName = 'BandReady · CC0 1.0';

const ieltsFeaturedSetId = 'set_festival_celebration_801';
const ieltsFeaturedArt = 'assets/content/ielts_speaking_featured.webp';
const ieltsFeaturedCovers = <String, String>{
  ieltsFeaturedSetId: ieltsFeaturedArt,
  'set_technology_001': 'assets/images/topics/advanced-technology-1.webp',
  'set_learning_skills_001': 'assets/images/topics/advanced-school-1.webp',
  'set_travel_journeys_001': 'assets/images/topics/advanced-travel-1.webp',
  'set_food_meals_001': 'assets/images/topics/advanced-food-1.webp',
  'set_teamwork_305': 'assets/images/topics/advanced-culture-2.webp',
  'set_green_space_202': 'assets/images/topics/advanced-nature-1.webp',
  'set_sport_free_time_001': 'assets/images/topics/advanced-sports-1.webp',
};

bool matchesIeltsTopic(IeltsSpeakingMock mock, String query) {
  final term = query.trim().toLowerCase();
  if (term.isEmpty) return true;
  return [
    ieltsTopicTitles[mock.id] ?? '',
    mock.title,
    mock.cue,
    ...mock.bullets,
    ...mock.part1,
    ...mock.part3,
  ].any((text) => text.toLowerCase().contains(term));
}

final ieltsSpeakingBankProvider = FutureProvider<List<IeltsSpeakingMock>>(
  (ref) async => decodeIeltsSpeakingBank(
    await rootBundle.loadString(ieltsSpeakingBankAsset),
  ),
);

List<IeltsSpeakingMock> decodeIeltsSpeakingBank(String text) =>
    (jsonDecode(text) as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(IeltsSpeakingMock.fromJson)
        .toList(growable: false);
