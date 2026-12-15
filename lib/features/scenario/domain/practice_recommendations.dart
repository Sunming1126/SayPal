import '../../learning_mode/models/learning_mode.dart';
import '../data/tutoring_catalog.dart';
import '../models/practice_catalog.dart';

typedef TutoringRecommendation = ({TutoringTheme theme, TutoringLesson lesson});

List<RoleplayScenario> recommendedRoleplays(
  List<RoleplayScenario> scenarios,
  LearningMode? mode, {
  bool featuredOnly = false,
}) {
  final matching = scenarios
      .map((scene) => scene.forLevel(mode))
      .whereType<RoleplayScenario>()
      .toList();
  if (!featuredOnly) return matching;
  final featured = matching.where((item) => item.featuredOrder != null).toList()
    ..sort((a, b) => a.featuredOrder!.compareTo(b.featuredOrder!));
  if (featured.isEmpty) return matching;
  if (mode == null) return featured;
  return [...featured, ...matching.where((item) => item.featuredOrder == null)];
}

/// Start with the learner's level and keep other levels available to browse.
List<RoleplayScenario> categoryRoleplays(
  List<RoleplayScenario> scenarios,
  String? categoryId,
  LearningMode? mode,
) {
  final matching = <RoleplayScenario>[];
  final otherLevels = <RoleplayScenario>[];
  for (final scene in scenarios) {
    if (scene.categoryId != categoryId) continue;
    final selected = scene.forLevel(mode);
    if (selected != null) {
      matching.add(selected);
    } else if (scene.forLevel(null) case final fallback?) {
      otherLevels.add(fallback);
    }
  }
  return [...matching, ...otherLevels];
}

Iterable<TutoringRecommendation> recommendedTutoring(
  LearningMode? mode, {
  bool onePerTheme = false,
}) sync* {
  for (final theme in tutoringThemes) {
    final matching = theme.lessons.where(
      (lesson) => mode == null || lesson.learningMode == mode,
    );
    for (final lesson in onePerTheme ? matching.take(1) : matching) {
      yield (theme: theme, lesson: lesson);
    }
  }
}
