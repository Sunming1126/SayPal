import '../../../core/services/local_store.dart';
import '../models/learning_mode.dart';

final class LearningModeRepository {
  const LearningModeRepository(this._store);

  final LocalStore _store;

  String _key(String? userId) => userId == null
      ? 'saypal.learningMode.guest'
      : 'saypal.learningMode.account.${Uri.encodeComponent(userId)}';

  Future<LearningMode?> load(String? userId) async =>
      LearningMode.parse(await _store.getString(_key(userId)));

  Future<void> save(String? userId, LearningMode mode) =>
      _store.setString(_key(userId), mode.name);
}
