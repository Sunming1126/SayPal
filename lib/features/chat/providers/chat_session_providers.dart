import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/local_store.dart';
import '../../../core/services/practice_storage_scope.dart';
import '../data/local_chat_session_repository.dart';
import '../models/chat_session.dart';

final chatStorageKeyProvider = Provider<String>(
  (ref) => ref.watch(practiceStorageScopeProvider).key('saypal.chat.sessions.v1'),
);

final chatSessionRepositoryProvider = Provider<LocalChatSessionRepository>(
  (Ref ref) => LocalChatSessionRepository(
    ref.watch(localStoreProvider),
    ref.watch(chatStorageKeyProvider),
  ),
);

final chatSessionHistoryProvider = FutureProvider.autoDispose<List<ChatSession>>(
  (ref) => ref.watch(chatSessionRepositoryProvider).load(),
);
