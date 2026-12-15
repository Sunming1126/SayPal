import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/local_store.dart';
import '../../../core/services/practice_storage_scope.dart';
import '../models/ielts_practice_progress.dart';
import '../models/ielts_speaking_mock.dart';

final ieltsPracticeStoreProvider = Provider<IeltsPracticeStore>(
  (ref) => IeltsPracticeStore(
    ref.watch(localStoreProvider),
    ref.watch(practiceStorageScopeProvider).key('saypal.ielts.practice.v1'),
  ),
);

/// Save text only. Raw microphone buffers stay in the practice page's memory.
class IeltsPracticeStore {
  IeltsPracticeStore(this._store, this._prefix);

  final LocalStore _store;
  final String _prefix;
  Future<void> _pending = Future.value();

  Future<IeltsPracticeProgress> load(IeltsSpeakingMock mock) async {
    await _pending;
    try {
      final data = await _store.getJson('$_prefix.${mock.id}');
      return IeltsPracticeProgress.restore(mock, data);
    } on FormatException {
      return IeltsPracticeProgress(IeltsSpeakingAttempt(mock));
    } on TypeError {
      return IeltsPracticeProgress(IeltsSpeakingAttempt(mock));
    }
  }

  Future<void> save(IeltsPracticeProgress progress) {
    progress.updatedAt = DateTime.now();
    final key = '$_prefix.${progress.attempt.mock.id}';
    final snapshot = progress.toJson();
    final write = _pending.then((_) => _store.setJson(key, snapshot));
    _pending = write.catchError((Object _) {});
    return write;
  }
}
