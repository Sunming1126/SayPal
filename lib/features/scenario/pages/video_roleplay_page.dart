import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../../core/widgets/common_widgets.dart';
import '../../realtime/voice/conversation_context.dart';
import '../../realtime/voice/pages/practice_conversation_page.dart';
import '../../realtime/voice/voice_conversation_providers.dart';
import '../data/lesson_video_startup.dart';
import '../data/tutoring_catalog.dart';
import '../data/video_roleplay_lessons.dart';
import '../providers/recent_practice_provider.dart';

class VideoRoleplayCatalogPage extends ConsumerStatefulWidget {
  const VideoRoleplayCatalogPage({super.key});

  @override
  ConsumerState<VideoRoleplayCatalogPage> createState() =>
      _VideoRoleplayCatalogPageState();
}

class _VideoRoleplayCatalogPageState
    extends ConsumerState<VideoRoleplayCatalogPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) => _VideoCatalogScaffold(
    content: (lessons) {
      final matching = lessons
          .where((lesson) {
            return '${lesson.title} ${lesson.englishTitle}'
                .toLowerCase()
                .contains(_query);
          })
          .toList(growable: false);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: '搜索 ${lessons.length} 节视频课',
              ),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: matching.isEmpty
                ? const Center(child: Text('没有找到匹配的课程'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: matching.length,
                    itemBuilder: (context, index) {
                      final lesson = matching[index];
                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 8,
                          ),
                          leading: const Icon(
                            Icons.play_circle_outline_rounded,
                          ),
                          title: Text(lesson.title),
                          subtitle: Text(lesson.englishTitle),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            warmUpLessonVideo(
                              lesson.id,
                              original: lesson.hasOriginal,
                            );
                            context.push(lesson.route);
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    },
  );
}

class VideoRoleplayLessonPage extends ConsumerWidget {
  const VideoRoleplayLessonPage({required this.lessonId, super.key});

  final String lessonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lesson = ref
        .watch(videoRoleplayLessonsProvider)
        .valueOrNull
        ?.where((lesson) => lesson.id == lessonId)
        .firstOrNull;
    if (lesson != null) {
      return VideoRoleplayPage(key: ValueKey(lesson.id), lesson: lesson);
    }
    return _VideoCatalogScaffold(
      content: (_) => const Center(child: Text('这节视频课暂不可用')),
    );
  }
}

class _VideoCatalogScaffold extends ConsumerWidget {
  const _VideoCatalogScaffold({required this.content});

  final Widget Function(List<VideoRoleplayLesson>) content;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('视频情景陪练')),
    body: ref
        .watch(videoRoleplayLessonsProvider)
        .when(
          data: content,
          loading: () => const LoadingView(),
          error: (_, _) => ErrorStateView(
            title: '暂时无法加载视频课',
            message: '请检查网络后重试。',
            onRetry: () => reloadVideoRoleplayLessons(ref),
          ),
        ),
  );
}

class VideoRoleplayPage extends ConsumerStatefulWidget {
  const VideoRoleplayPage({required this.lesson, super.key});

  final VideoRoleplayLesson lesson;

  @override
  ConsumerState<VideoRoleplayPage> createState() => _VideoRoleplayPageState();
}

class _VideoRoleplayPageState extends ConsumerState<VideoRoleplayPage>
    with WidgetsBindingObserver {
  static final _covers = {
    for (final theme in tutoringThemes)
      for (final lesson in theme.videoLessons) lesson.videoId: lesson.artwork,
  };

  late final ConversationContext _context = widget.lesson.toContext();
  PreparedLessonVideo? _video;
  VideoPlayerController? _player;
  bool _videoError = false;
  bool _watched = false;
  bool _preparing = false;
  bool _practicing = false;
  bool _foreground = true;
  late bool _useOriginal = widget.lesson.hasOriginal;
  bool _playWhenReady = true;
  bool _recovering = false;
  Timer? _stallTimer;
  int _videoLoadGeneration = 0;
  Duration _lastVideoPosition = Duration.zero;
  Stopwatch? _playbackClock;
  int _bufferingCount = 0;
  bool _loggedPlaybackStart = false;
  bool _wasBuffering = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The lesson tap already expresses playback intent. A slow cover image
    // or an unavailable origin metadata endpoint must not block the MP4.
    unawaited(_loadVideo());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final lesson = widget.lesson;
      unawaited(
        ref.read(recentPracticeProvider.notifier).record((
          title: lesson.title,
          route: lesson.route,
          tutoring: true,
        )),
      );
    });
  }

  Future<void> _loadVideo({
    Duration position = Duration.zero,
    bool recovering = false,
  }) async {
    final generation = ++_videoLoadGeneration;
    _disposePlayer();
    _recovering = recovering;
    _lastVideoPosition = position;
    setState(() => _videoError = false);
    if (kDebugMode) {
      _playbackClock = Stopwatch()..start();
      _bufferingCount = 0;
      _loggedPlaybackStart = false;
      _wasBuffering = false;
    }
    final hosted = _useOriginal
        ? widget.lesson.originalVideoUri ?? widget.lesson.videoUri
        : widget.lesson.videoUri;
    // Resolve a fresh signed URL only on recovery. Standalone videos have
    // no alternate origin and get a single reconnect to the same MP4.
    final direct = recovering
        ? await widget.lesson
              .resolveOrigin(original: _useOriginal)
              .timeout(const Duration(seconds: 3), onTimeout: () => null)
        : null;
    if (!_isCurrentLoad(generation)) return;
    final video = _video = ref
        .read(lessonVideoStartupProvider)
        .take(direct ?? hosted);
    final player = video.player;
    try {
      final initialized = await video.ready;
      if (!_isCurrentLoad(generation)) return;
      if (!initialized) {
        _recoverVideo();
        return;
      }
      if (position > Duration.zero) {
        await player.seekTo(position).timeout(const Duration(seconds: 4));
        if (!_isCurrentLoad(generation)) return;
      }
      if (kDebugMode) {
        debugPrint(
          'SayPal video ${widget.lesson.id}: source '
          '${direct == null ? 'hosted' : 'origin'}',
        );
      }
      player.addListener(_onVideoChanged);
      setState(() => _player = player);
      if (_foreground && _playWhenReady) await player.play();
    } catch (_) {
      if (_isCurrentLoad(generation)) _recoverVideo();
    }
  }

  bool _isCurrentLoad(int generation) =>
      mounted && !_practicing && generation == _videoLoadGeneration;

  void _selectQuality(bool original) {
    if (_useOriginal == original) return;
    setState(() => _useOriginal = original);
    unawaited(_loadVideo(position: _lastVideoPosition));
  }

  void _recoverVideo() {
    // A player error can occur inside notifyListeners. Defer disposing the
    // failed controller and ignore callbacks from a previous quality/route.
    final failed = _video;
    scheduleMicrotask(() {
      if (!mounted || failed == null || !identical(failed, _video)) return;
      if (_recovering) {
        _disposePlayer();
        setState(() => _videoError = true);
      } else {
        unawaited(_loadVideo(position: _lastVideoPosition, recovering: true));
      }
    });
  }

  void _onVideoChanged() {
    final value = _player!.value;
    if (value.hasError) {
      _recoverVideo();
      return;
    }
    if (value.isCompleted) _playWhenReady = false;
    if (_foreground &&
        _playWhenReady &&
        (value.isBuffering || value.isPlaying)) {
      if (_stallTimer == null || value.position != _lastVideoPosition) {
        _stallTimer?.cancel();
        _stallTimer = Timer(const Duration(seconds: 6), _recoverVideo);
      }
    } else {
      _cancelStallTimer();
    }
    _lastVideoPosition = value.position;
    if (kDebugMode) _logPlayback(value);
    if (value.isCompleted && !_watched) {
      setState(() => _watched = true);
    }
    if (!_foreground || _preparing || value.isBuffering) {
      return;
    }
    if (value.isCompleted ||
        (value.isPlaying &&
            value.position > Duration.zero &&
            value.duration - value.position <= const Duration(seconds: 12))) {
      _preparing = true;
      unawaited(
        ref.read(voiceConversationProvider(_context).notifier).connect(),
      );
    }
  }

  void _logPlayback(VideoPlayerValue value) {
    if (!_loggedPlaybackStart && value.position > Duration.zero) {
      _loggedPlaybackStart = true;
      debugPrint(
        'SayPal video ${widget.lesson.id}: playing '
        '+${_playbackClock?.elapsedMilliseconds}ms',
      );
    }
    if (_loggedPlaybackStart && value.isBuffering && !_wasBuffering) {
      _bufferingCount++;
    }
    _wasBuffering = value.isBuffering;
    if (value.isCompleted && !_watched) {
      debugPrint(
        'SayPal video ${widget.lesson.id}: completed '
        '${value.duration.inMilliseconds}ms, $_bufferingCount buffering events',
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_practicing) return;
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) _cancelStallTimer();
    if (_foreground && _playWhenReady) {
      final player = _player;
      if (player != null && !player.value.isPlaying) {
        unawaited(_togglePlayback(player));
      }
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(_player?.pause());
      if (_preparing) {
        _preparing = false;
        unawaited(
          ref.read(voiceConversationProvider(_context).notifier).pause(),
        );
      }
    }
  }

  void _cancelStallTimer() {
    _stallTimer?.cancel();
    _stallTimer = null;
  }

  void _disposePlayer() {
    _cancelStallTimer();
    _player?.removeListener(_onVideoChanged);
    _player = null;
    _video?.dispose();
    _video = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _videoLoadGeneration++;
    _disposePlayer();
    super.dispose();
  }

  Future<void> _togglePlayback(VideoPlayerController player) async {
    try {
      if (player.value.isPlaying) {
        _playWhenReady = false;
        await player.pause();
      } else {
        if (player.value.isCompleted) await player.seekTo(Duration.zero);
        if (!_foreground || !identical(_player, player)) return;
        _playWhenReady = true;
        await player.play();
      }
    } catch (_) {
      if (mounted && identical(_player, player)) {
        _recoverVideo();
      }
    }
  }

  void _startPractice() {
    _videoLoadGeneration++;
    _disposePlayer();
    unawaited(
      ref
          .read(voiceConversationProvider(_context).notifier)
          .activate(keepConnected: true),
    );
    setState(() => _practicing = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_practicing) {
      return PracticeConversationPage(
        context: _context,
        welcome: widget.lesson.opening,
        objectives: widget.lesson.objectives,
        finishedLabel: '视频情景陪练结束',
        showFavorite: false,
      );
    }

    // Hold the warm connection until the conversation page watches it.
    ref.listen(voiceConversationProvider(_context), (_, _) {});
    final player = _player;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.lesson.title),
        actions: [
          if (widget.lesson.hasOriginal)
            PopupMenuButton<bool>(
              tooltip: '选择清晰度',
              initialValue: _useOriginal,
              onSelected: _selectQuality,
              itemBuilder: (context) => const [
                PopupMenuItem(value: false, child: Text('原课默认清晰度')),
                PopupMenuItem(value: true, child: Text('原画')),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(child: Text(_useOriginal ? '原画' : '清晰度')),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: _videoError
                    ? _playbackError()
                    : player == null
                    ? _videoPreview()
                    : ValueListenableBuilder<VideoPlayerValue>(
                        valueListenable: player,
                        child: VideoPlayer(player),
                        builder: (context, value, video) {
                          if (value.hasError || !value.isInitialized) {
                            return _videoPreview();
                          }
                          return Padding(
                            padding: const EdgeInsets.all(12),
                            child: AspectRatio(
                              aspectRatio: value.aspectRatio,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Positioned.fill(child: video!),
                                    if (value.isBuffering)
                                      const CircularProgressIndicator(
                                        semanticsLabel: '正在缓冲视频',
                                      ),
                                    if (!value.isBuffering)
                                      Positioned(
                                        left: 8,
                                        bottom: 12,
                                        child: IconButton.filled(
                                          tooltip: value.isPlaying
                                              ? '暂停'
                                              : value.isCompleted
                                              ? '重播'
                                              : '播放',
                                          onPressed: () =>
                                              _togglePlayback(player),
                                          icon: Icon(
                                            value.isPlaying
                                                ? Icons.pause_rounded
                                                : value.isCompleted
                                                ? Icons.replay_rounded
                                                : Icons.play_arrow_rounded,
                                          ),
                                        ),
                                      ),
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: VideoProgressIndicator(
                                        player,
                                        allowScrubbing: false,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _startPractice,
                  icon: const Icon(Icons.record_voice_over_outlined),
                  label: Text(_watched ? '开始 AI 教学' : '跳过视频，开始 AI 教学'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _videoPreview() => Padding(
    padding: const EdgeInsets.all(12),
    child: AspectRatio(
      aspectRatio: 9 / 16,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ColoredBox(
          color: const Color(0xFF171C28),
          child: Stack(
            alignment: Alignment.center,
            fit: StackFit.expand,
            children: [
              if (_covers[widget.lesson.id] case final cover?)
                Image.asset(
                  cover,
                  fit: BoxFit.contain,
                  semanticLabel: '视频封面',
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                )
              else
                Image.network(
                  widget.lesson.coverUri.toString(),
                  fit: BoxFit.contain,
                  semanticLabel: '视频封面',
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              const Center(
                child: CircularProgressIndicator(
                  color: Colors.white,
                  semanticsLabel: '正在加载视频',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _playbackError() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Text('暂时无法播放教学视频'),
      TextButton(
        onPressed: () {
          _playWhenReady = true;
          unawaited(_loadVideo(position: _lastVideoPosition));
        },
        child: const Text('重试'),
      ),
    ],
  );
}
