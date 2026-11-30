import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/local_store.dart';

final activityStreakProvider = AsyncNotifierProvider<ActivityStreak, int>(
  ActivityStreak.new,
);

class ActivityStreak extends AsyncNotifier<int> {
  static const _key = 'saypal.activity.streak';
  int? _recordedDay;

  @override
  Future<int> build() => _recordToday();

  void recordForeground() {
    if (_recordedDay != null && _recordedDay != _today()) ref.invalidateSelf();
  }

  Future<int> _recordToday() async {
    final store = ref.read(localStoreProvider);
    final previous = await store.getJson(_key);
    final today = _today();
    final previousDay = previous?['day'];
    final count = (previous?['count'] as int?) ?? 0;
    _recordedDay = today;
    if (today == previousDay) return count;
    final next = previousDay == today - 1 ? count + 1 : 1;
    await store.setJson(_key, {'day': today, 'count': next});
    return next;
  }

  int _today() {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }
}
