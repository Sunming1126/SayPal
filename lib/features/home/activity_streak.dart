import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/local_store.dart';

typedef CheckIn = ({int count, bool checkedIn});

final activityStreakProvider = AsyncNotifierProvider<ActivityStreak, CheckIn>(
  ActivityStreak.new,
);

class ActivityStreak extends AsyncNotifier<CheckIn> {
  static const _key = 'saypal.activity.streak';
  int? _loadedDay;
  bool _checkingIn = false;

  @override
  Future<CheckIn> build() => _readToday();

  void recordForeground() {
    if (_loadedDay != _today()) ref.invalidateSelf();
  }

  Future<CheckIn> _readToday() async {
    final previous = await ref.watch(localStoreProvider).getJson(_key);
    final today = _today();
    final previousDay = previous?['day'];
    final count = (previous?['count'] as int?) ?? 0;
    _loadedDay = today;
    return (
      count: previousDay == today || previousDay == today - 1 ? count : 0,
      checkedIn: previousDay == today,
    );
  }

  Future<void> checkIn() async {
    if (_checkingIn) return;
    _checkingIn = true;
    try {
      final store = ref.read(localStoreProvider);
      final previous = await store.getJson(_key);
      final today = _today();
      final previousDay = previous?['day'];
      final oldCount = (previous?['count'] as int?) ?? 0;
      final count = switch (previousDay) {
        final int day when day == today => oldCount,
        final int day when day == today - 1 => oldCount + 1,
        _ => 1,
      };
      if (previousDay != today) {
        await store.setJson(_key, {'day': today, 'count': count});
      }
      _loadedDay = today;
      state = AsyncData((count: count, checkedIn: true));
    } finally {
      _checkingIn = false;
    }
  }

  int _today() {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }
}
