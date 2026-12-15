import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../learning_mode/models/learning_mode.dart';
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

  @override
  void initState() {
    super.initState();
    unawaited(
      prefetchTutoringVideoChapters(
        widget.theme.videoLessons
            .where((lesson) => !lesson.standaloneVideo)
            .map((lesson) => lesson.chapterId),
      ),
    );
    for (final lesson in widget.theme.lessons) {
      if (lesson.id == widget.initialLessonId) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_openLesson(lesson));
        });
      }
    }
  }

  Future<void> _openLesson(TutoringLesson lesson) async {
    if (lesson.guide != null) {
      if (_openingLesson) return;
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
    if (!hasNativeOralPractice || lesson.standaloneVideo) {
      context.push('/scenario/video-practice/${lesson.videoId}');
      return;
    }
    if (_openingLesson) return;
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
    final lessons = theme.lessons
        .where((lesson) => _filter == null || lesson.learningMode == _filter)
        .toList();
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
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          itemCount: lessons.isEmpty ? 2 : lessons.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            if (index == 0) {
              return LearningModeFilter(
                value: _filter,
                onChanged: (mode) => setState(() => _filter = mode),
              );
            }
            if (lessons.isEmpty) return const Text('暂无该难度的课程。');
            final lesson = lessons[index - 1];
            return SizedBox(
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
