import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/local_store.dart';
import '../../../core/services/practice_storage_scope.dart';
import '../../statistics/providers/statistics_providers.dart';
import '../data/tutoring_catalog.dart';
import '../data/video_roleplay_lessons.dart';
import '../models/practice_catalog.dart';
import '../pages/oral_practice_entry_page.dart';
import 'practice_providers.dart';

typedef RecentPractice = ({String title, String route, bool tutoring});

extension RecentPracticeKind on RecentPractice {
  bool get isIelts => route.startsWith('/scenario/ielts-speaking/');
  String get featureLabel => isIelts ? '雅思口语' : tutoring ? '家教课' : '角色扮演';
}

final recentPracticeProvider =
    AsyncNotifierProvider<RecentPracticeController, List<RecentPractice>>(
      RecentPracticeController.new,
    );

class RecentPracticeController extends AsyncNotifier<List<RecentPractice>> {
  static const _key = 'saypal.practice.recent';

  @override
  Future<List<RecentPractice>> build() async {
    final key = ref.watch(practiceStorageScopeProvider).key(_key);
    final rows = await ref.watch(localStoreProvider).getJsonList(key) ?? [];
    return [
      for (final row in rows)
        if (row is Map && row['title'] is String && row['route'] is String)
          (
            title: row['title'] as String,
            route: row['route'] as String,
            tutoring: row['tutoring'] == true,
          ),
    ];
  }

  Future<void> record(RecentPractice entry) async {
    final store = ref.read(localStoreProvider);
    final scope = ref.read(practiceStorageScopeProvider);
    try {
      await future;
      if (ref.read(practiceStorageScopeProvider) != scope) return;
      final entries = [
        entry,
        ...state.requireValue.where((item) => item.route != entry.route),
      ];
      state = AsyncData(entries);
      await store.setJsonList(scope.key(_key), [
        for (final item in entries)
          {'title': item.title, 'route': item.route, 'tutoring': item.tutoring},
      ]);
    } on Exception catch (_) {
      // A local history write should never interrupt a practice session.
    }
  }
}

final _previousPracticeProvider = FutureProvider.autoDispose<List<RecentPractice>>((
  ref,
) async {
  final recordsFuture = ref
      .watch(learningRecordRepositoryProvider)
      .loadAllRecords();
  final catalog = ref.watch(roleplayCollectionProvider).valueOrNull;
  final drafts =
      ref.watch(customScenesProvider).valueOrNull ?? const <CustomSceneDraft>[];
  final records = await recordsFuture;
  final scenarios = {
    for (final item in catalog?.scenarios ?? const <RoleplayScenario>[])
      item.id: item,
  };
  final custom = {for (final item in drafts) item.id: item};
  final lessons = {
    for (final theme in tutoringThemes)
      for (final lesson in theme.videoLessons)
        'video-${lesson.videoId}': (
          title: lesson.title,
          route: hasNativeOralPractice
              ? '${theme.route}?lesson=${lesson.id}'
              : '/scenario/video-practice/${lesson.videoId}',
        ),
  };
  final entries = <RecentPractice>[];
  for (final record in records.reversed) {
    if (record.feature != '情景扮演') continue;
    final scenario = scenarios[record.contentId];
    if (scenario != null) {
      entries.add((
        title: scenario.title,
        route: '/scenario/roleplay/${scenario.id}',
        tutoring: false,
      ));
      continue;
    }
    final draft = custom[record.contentId];
    if (draft != null) {
      entries.add((
        title: draft.title,
        route:
            '/scenario/roleplay/custom/saved?scene=${Uri.encodeComponent(draft.id)}',
        tutoring: false,
      ));
      continue;
    }
    final lesson = lessons[record.contentId];
    if (lesson != null) {
      entries.add((title: lesson.title, route: lesson.route, tutoring: true));
      continue;
    }
    final videoRoute = VideoRoleplayLesson.routeFromCatalogId(record.contentId);
    if (videoRoute != null && !hasNativeOralPractice) {
      entries.add((title: '视频家教课', route: videoRoute, tutoring: true));
    }
  }
  return entries;
});

final allRecentPracticeProvider = Provider<List<RecentPractice>>((ref) {
  final recent = ref.watch(recentPracticeProvider).valueOrNull ?? [];
  final previous = ref.watch(_previousPracticeProvider).valueOrNull ?? [];
  final seen = <String>{};
  return [
    for (final entry in [...recent, ...previous])
      if (seen.add(entry.route)) entry,
  ];
});
