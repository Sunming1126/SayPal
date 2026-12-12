import '../../learning_mode/models/learning_mode.dart';
import '../data/tutoring_catalog.dart';
import '../models/practice_catalog.dart';

typedef TutoringRecommendation = ({TutoringTheme theme, TutoringLesson lesson});

List<RoleplayScenario> recommendedRoleplays(
  List<RoleplayScenario> scenarios,
  LearningMode? mode, {
  bool featuredOnly = false,
}) {
  if (mode != null) {
    return scenarios
        .where((scenario) => scenario.learningMode == mode)
        .toList();
  }
  if (!featuredOnly) return scenarios;
  final featured =
      scenarios.where((item) => item.featuredOrder != null).toList()
        ..sort((a, b) => a.featuredOrder!.compareTo(b.featuredOrder!));
  return featured.isEmpty ? scenarios : featured;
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
