import 'dart:convert';

import 'package:flutter/services.dart';

import '../../learning_mode/models/learning_mode.dart';
import '../models/practice_catalog.dart';

class PracticeCatalogRepository {
  Future<RoleplayCatalog> catalog() async {
    final source = await rootBundle.loadString(
      'assets/content/roleplay_catalog.json',
    );
    final raw = jsonDecode(source) as Map<String, dynamic>;
    final entries = (raw['categories'] as List).cast<Map<String, dynamic>>();
    final categories = entries.map(RoleplayCategory.fromJson).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final additions = await Future.wait([
      for (final category in entries)
        if (category['additionalScenes'] case final String file)
          _loadLevelledScenes(category, file),
    ]);
    final legacy = (raw['scenarios'] as List).cast<Map<String, dynamic>>();
    final scenarios = [
      ...legacy.map(RoleplayScenario.fromJson),
      ...additions.expand((items) => items),
    ];
    return RoleplayCatalog(categories: categories, scenarios: scenarios);
  }

  // New packs store each script once. Routes without a level use the
  // designated default, while older inline scenes retain their own scripts.
  Future<List<RoleplayScenario>> _loadLevelledScenes(
    Map<String, dynamic> category,
    String file,
  ) async {
    final data = await rootBundle.loadString('assets/content/$file');
    final rows = (jsonDecode(data) as List).cast<Map<String, dynamic>>();
    return rows.map((row) {
      final level = LearningMode.values.byName(row['defaultLevel'] as String);
      final variants = row['variants'] as Map<String, dynamic>;
      return RoleplayScenario.fromJson({
        ...row,
        ...variants[level.name] as Map<String, dynamic>,
        'categoryId': category['id'],
        'category': category['title'],
        'difficulty': level.label,
      });
    }).toList();
  }

  Future<List<RoleplayScenario>> roleplays() async {
    return (await catalog()).scenarios;
  }
}
