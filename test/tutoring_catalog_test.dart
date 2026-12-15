import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/features/scenario/data/tutoring_catalog.dart';

void main() {
  test('video warmup selects the original wherever the library has one', () {
    final rows =
        jsonDecode(
              File(
                'assets/content/video_roleplay_catalog.json',
              ).readAsStringSync(),
            )
            as List;
    final originals = {
      for (final row in rows)
        if (row['hasOriginal'] == true) row['id'],
    };
    expect(originals, hasLength(120));
    expect({
      for (final theme in tutoringThemes)
        for (final lesson in theme.videoLessons)
          if (lesson.hasOriginalVideo) lesson.videoId,
    }, originals);
  });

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
