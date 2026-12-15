import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import 'video_roleplay_lessons.dart';

/// Called on a lesson tap, never while building the catalogue.
void warmUpLessonVideo(String lessonId, {required bool original}) =>
    _startup.warm(lessonVideoUri(lessonId, original: original));

final _startup = LessonVideoStartup();

final lessonVideoStartupProvider = Provider<LessonVideoStartup>((ref) {
  ref.onDispose(_startup.discard);
  return _startup;
});

/// One unclaimed player at most. Ownership passes to the page on [take].
class LessonVideoStartup {
  LessonVideoStartup({
    VideoPlayerController Function(Uri)? create,
    this.expiry = const Duration(seconds: 5),
  }) : _create = create ?? VideoPlayerController.networkUrl;

  final VideoPlayerController Function(Uri) _create;
  final Duration expiry;
  PreparedLessonVideo? _pending;
  Timer? _timer;

  void warm(Uri source) {
    if (_pending?.source == source) return;
    discard();
    _pending = PreparedLessonVideo._(source, _create(source));
    _timer = Timer(expiry, discard);
  }

  PreparedLessonVideo take(Uri source) {
    final pending = _pending;
    if (pending != null && pending.source == source) {
      _timer?.cancel();
      _pending = null;
      return pending;
    }
    discard();
    return PreparedLessonVideo._(source, _create(source));
  }

  void discard() {
    _timer?.cancel();
    _pending?.dispose();
    _pending = null;
  }
}

class PreparedLessonVideo {
  PreparedLessonVideo._(this.source, this.player) {
    ready = _initialize();
  }

  final Uri source;
  final VideoPlayerController player;
  late final Future<bool> ready;
  bool _disposed = false;

  Future<bool> _initialize() async {
    try {
      await player.initialize().timeout(const Duration(seconds: 7));
      return !_disposed && !player.value.hasError;
    } catch (_) {
      // The page can try the alternate source even if initialization failed
      // before navigation completed.
      return false;
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(player.dispose());
  }
}
