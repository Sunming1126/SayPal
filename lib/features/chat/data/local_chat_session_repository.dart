import '../../../core/services/local_store.dart';
import '../models/chat_session.dart';

class LocalChatSessionRepository {
  LocalChatSessionRepository(this._store, this._storageKey);

  final String _storageKey;
  static const int _maxSessions = 50;

  final LocalStore _store;
  Future<void> _writes = Future<void>.value();

  Future<List<ChatSession>> load() => _writes.then((_) => _read());

  Future<List<ChatSession>> _read() async {
    final List<dynamic> raw =
        await _store.getJsonList(_storageKey) ?? const <dynamic>[];
    final List<ChatSession> sessions = raw
        .whereType<Map>()
        .map(
          (Map<dynamic, dynamic> item) => ChatSession.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
    sessions.sort(
      (ChatSession left, ChatSession right) =>
          right.updatedAt.compareTo(left.updatedAt),
    );
    return sessions;
  }

  // A reply can arrive as several subtitles followed by translations. Avoid
  // allowing a slower, older read-modify-write to replace the newest history.
  Future<List<ChatSession>> save(ChatSession session) {
    final result = _writes.then((_) => _save(session));
    _writes = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<List<ChatSession>> _save(ChatSession session) async {
    final List<ChatSession> sessions = await _read();
    final List<ChatSession> next = <ChatSession>[
      session,
      ...sessions.where((ChatSession item) => item.id != session.id),
    ].take(_maxSessions).toList(growable: false);
    await _store.setJsonList(
      _storageKey,
      next.map((ChatSession item) => item.toJson()).toList(),
    );
    return next;
  }
}
