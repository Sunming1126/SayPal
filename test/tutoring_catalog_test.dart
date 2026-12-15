import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/features/scenario/data/tutoring_catalog.dart';

void main() {
  test(
    'all tutoring videos have a unique catalogue entry and bundled artwork',
    () {
      final lessons = tutoringThemes
          .expand((theme) => theme.videoLessons)
          .toList();
      final expectedVideoIds = {
        for (var number = 1; number <= 120; number++)
          'lesson-${number.toString().padLeft(3, '0')}',
        'clever-rat',
        'teachers-office',
        'meet-robin',
        'favorite-animal',
      };
      expect(lessons.map((lesson) => lesson.videoId).toSet(), expectedVideoIds);
      expect(lessons, hasLength(expectedVideoIds.length));
      for (final lesson in lessons) {
        expect(File(lesson.artwork).existsSync(), isTrue, reason: lesson.title);
      }
    },
  );
}
