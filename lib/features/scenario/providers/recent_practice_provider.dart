import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/local_store.dart';

typedef RecentPractice = ({String title, String route, bool tutoring});

final recentPracticeProvider =
    AsyncNotifierProvider<RecentPracticeController, List<RecentPractice>>(
      RecentPracticeController.new,
    );

class RecentPracticeController extends AsyncNotifier<List<RecentPractice>> {
  static const _key = 'saypal.practice.recent';

  @override
  Future<List<RecentPractice>> build() async {
    final rows = await ref.watch(localStoreProvider).getJsonList(_key) ?? [];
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
    try {
      await future;
      final entries = [
        entry,
        ...state.requireValue
            .where((item) => item.route != entry.route)
            .take(7),
      ];
      state = AsyncData(entries);
      await store.setJsonList(_key, [
        for (final item in entries)
          {'title': item.title, 'route': item.route, 'tutoring': item.tutoring},
      ]);
    } on Exception catch (_) {
      // A local history write should never interrupt a practice session.
    }
  }
}
