import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../learning_mode/models/learning_mode.dart';
import '../data/lesson_video_startup.dart';
import '../data/tutoring_catalog.dart';
import '../providers/recent_practice_provider.dart';
import '../widgets/roleplay_artwork.dart';
import '../widgets/roleplay_theme_card.dart';
import '../widgets/learning_mode_filter.dart';
import 'oral_practice_entry_page.dart';
import 'guided_tutoring_page.dart';

class TutoringThemePage extends ConsumerStatefulWidget {
  const TutoringThemePage({
    required this.theme,
    this.initialLessonId,
    super.key,
  });

  final TutoringTheme theme;
  final String? initialLessonId;

  @override
  ConsumerState<TutoringThemePage> createState() => _TutoringThemePageState();
}

class _TutoringThemePageState extends ConsumerState<TutoringThemePage> {
  bool _openingLesson = false;
  LearningMode? _filter;
  final _scroll = ScrollController();
  final _videoRows = <String, GlobalKey>{};
  Timer? _prefetchTimer;
  List<String> _lastPrefetch = const [];

  List<TutoringLesson> get _lessons => widget.theme.lessons
      .where((lesson) => _filter == null || lesson.learningMode == _filter)
      .toList();

  @override
  void initState() {
    super.initState();
    if (hasNativeOralPractice) _scroll.addListener(_schedulePrefetch);
    for (final lesson in widget.theme.lessons) {
      if (lesson.id == widget.initialLessonId) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_openLesson(lesson));
        });
        return;
      }
    }
    _schedulePrefetch();
  }

  @override
  void dispose() {
    _prefetchTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  bool _isNativeVideo(TutoringLesson lesson) =>
      hasNativeOralPractice && lesson.guide == null && !lesson.standaloneVideo;

  bool _isVisible(TutoringLesson lesson) {
    final row = _videoRows[lesson.id]?.currentContext?.findRenderObject();
    if (row is! RenderBox || !row.attached || !row.hasSize) return false;
    final viewport = RenderAbstractViewport.maybeOf(row);
    if (viewport == null) return false;
    final top = row.localToGlobal(Offset.zero, ancestor: viewport).dy;
    return top < viewport.paintBounds.height && top + row.size.height > 0;
  }

  void _schedulePrefetch() {
    if (!hasNativeOralPractice) return;
    _prefetchTimer?.cancel();
    _prefetchTimer = Timer(const Duration(milliseconds: 200), () {
      if (!mounted ||
          _openingLesson ||
          ModalRoute.isCurrentOf(context) != true) {
        return;
      }
      // Measure the actual visible rows: the difficulty chips can wrap, and
      // ListView also builds off-screen cards in its cache area.
      final ids = _lessons
          .where(_isNativeVideo)
          .skipWhile((lesson) => !_isVisible(lesson))
          .take(2)
          .map((lesson) => lesson.videoId)
          .toList();
      if (ids.isEmpty || listEquals(ids, _lastPrefetch)) return;
      _lastPrefetch = ids;
      unawaited(prefetchLessonVideos(ids));
    });
  }

  Future<void> _openLesson(TutoringLesson lesson) async {
    _prefetchTimer?.cancel();
    if (_openingLesson) return;
    if (lesson.guide != null) {
      _openingLesson = true;
      try {
        unawaited(
          ref.read(recentPracticeProvider.notifier).record((
            title: lesson.title,
            route: '${widget.theme.route}?lesson=${lesson.id}',
            tutoring: true,
          )),
        );
        await Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => GuidedTutoringPage(lesson: lesson)),
        );
      } finally {
        _openingLesson = false;
      }
      return;
    }
    if (!_isNativeVideo(lesson)) {
      _openingLesson = true;
      try {
        warmUpLessonVideo(lesson.videoId, original: lesson.hasOriginalVideo);
        await context.push('/scenario/video-practice/${lesson.videoId}');
      } finally {
        _openingLesson = false;
      }
      return;
    }
    _openingLesson = true;
    try {
      final recent = ref.read(recentPracticeProvider.notifier);
      await openTutoringLesson(lesson);
      unawaited(
        recent.record((
          title: lesson.title,
          route: '${widget.theme.route}?lesson=${lesson.id}',
          tutoring: true,
        )),
      );
    } on Exception catch (error) {
      if (mounted) {
        final message =
            error is PlatformException && error.code == 'tutoring_call_active'
            ? '请先返回并结束当前家教通话'
            : '暂时无法打开课程，请重试';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      _openingLesson = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final lessons = _lessons;
    final color = Color(theme.color);
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FC),
      appBar: AppBar(
        title: Text(theme.title),
        backgroundColor: const Color(0xFFF8F9FC),
      ),
      body: SafeArea(
        top: false,
        child: ListView.separated(
          key: const ValueKey('tutoring-lesson-list'),
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          itemCount: lessons.isEmpty ? 2 : lessons.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            if (index == 0) {
              return LearningModeFilter(
                value: _filter,
                onChanged: (mode) {
                  setState(() => _filter = mode);
                  _schedulePrefetch();
                },
              );
            }
            if (lessons.isEmpty) return const Text('暂无该难度的课程。');
            final lesson = lessons[index - 1];
            return SizedBox(
              key: _isNativeVideo(lesson)
                  ? _videoRows.putIfAbsent(lesson.id, GlobalKey.new)
                  : null,
              height: 178,
              child: Align(
                child: RoleplayThemeCard(
                  key: ValueKey('tutoring-lesson-${lesson.id}'),
                  maxWidth: 500,
                  title: lesson.title,
                  subtitle:
                      '${lesson.englishTitle}\n${lesson.learningMode.label}${lesson.guide == null ? '' : ' · AI 专项课'}',
                  color: color,
                  artwork: FractionallySizedBox(
                    widthFactor: 0.70,
                    alignment: Alignment.centerRight,
                    child: RoleplayArtwork(
                      asset: lesson.artwork,
                      fallback: color,
                    ),
                  ),
                  onTap: () => _openLesson(lesson),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
