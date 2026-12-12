import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/local_store.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/learning_mode_repository.dart';
import '../models/learning_mode.dart';

final learningModeRepositoryProvider = Provider<LearningModeRepository>(
  (ref) => LearningModeRepository(ref.watch(localStoreProvider)),
);

final accountLearningModeProvider = FutureProvider.autoDispose
    .family<LearningMode?, String?>((ref, userId) {
      return ref.watch(learningModeRepositoryProvider).load(userId);
    });

final learningModeProvider = FutureProvider<LearningMode?>((ref) {
  final session = ref.watch(authSessionProvider);
  final activeAccount = session.valueOrNull;
  if (session.isLoading && !session.hasValue) {
    final repository = ref.watch(learningModeRepositoryProvider);
    return ref
        .watch(authSessionProvider.future)
        .then((session) => repository.load(session?.userId));
  }
  return ref.watch(accountLearningModeProvider(activeAccount?.userId).future);
});
