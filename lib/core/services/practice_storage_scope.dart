import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/auth_providers.dart';

/// Legacy records have no owner. Keep them local to the device guest and
/// never assign them to the first account that happens to sign in.
class PracticeStorageScope {
  const PracticeStorageScope(this.userId);

  final String? userId;

  String key(String name) {
    final id = userId;
    if (id == null) return name;
    return '$name.user.${base64Url.encode(utf8.encode(id))}';
  }
}

final practiceStorageScopeProvider = Provider<PracticeStorageScope>((ref) {
  final session = ref.watch(authSessionProvider);
  // Do not transiently display guest history while restoring a signed-in user.
  if (!session.hasValue) return const _UnresolvedScope();
  return PracticeStorageScope(session.valueOrNull?.userId);
});

class _UnresolvedScope extends PracticeStorageScope {
  const _UnresolvedScope() : super(null);

  @override
  String key(String name) => '$name.pending';
}
